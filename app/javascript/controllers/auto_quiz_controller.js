import { Controller } from "@hotwired/stimulus"

// Full-auto vocal quiz (iOS-friendly): the whole game stays on ONE page, so a
// single tap on "C'est parti" unlocks audio playback for the entire session
// (iOS Safari only allows audio.play() after a user gesture, and a Turbo
// navigation would reset it). Loop per question, without any page reload:
//   play the Mistral TTS audio -> auto-record the answer -> detect silence ->
//   submit via fetch (JSON) -> next question -> ... -> redirect to results.
export default class extends Controller {
  static targets = ["progress", "count", "label", "audio", "status", "startBtn", "finishBtn"]
  static values = { gameId: Number }

  connect() {
    this.chunks = []
    this.mediaRecorder = null
    this.stream = null
    this.audioCtx = null
    this.recording = false
    this.currentQuestion = null
    // Preload the first question (and warm the TTS cache) before the tap, so
    // play() can be called directly inside the user gesture.
    this.fetchNext().then((q) => { this.firstQuestion = q }).catch(() => {})
  }

  disconnect() {
    this.stopStream()
    if (this.audioCtx) this.audioCtx.close()
  }

  // Single user gesture: unlock AudioContext + ask for the mic, then run.
  async start() {
    this.startBtnTarget.classList.add("d-none")
    this.setStatus("Préparation...")

    const AudioContextClass = window.AudioContext || window.webkitAudioContext
    if (AudioContextClass) {
      this.audioCtx = new AudioContextClass()
      if (this.audioCtx.resume) await this.audioCtx.resume()
    }

    if (!navigator.mediaDevices?.getUserMedia || typeof MediaRecorder === "undefined") {
      this.setStatus("L'enregistrement audio n'est pas disponible sur ce navigateur.")
      this.startBtnTarget.classList.remove("d-none")
      return
    }

    try {
      this.stream = await navigator.mediaDevices.getUserMedia({ audio: true })
    } catch (error) {
      this.setStatus("Micro inaccessible : autorise le micro pour ce site dans Réglages iOS > Safari.")
      this.startBtnTarget.classList.remove("d-none")
      return
    }

    this.runLoop(this.firstQuestion)
  }

  async runLoop(first) {
    let q = first || await this.fetchNext()
    while (q && !q.done) {
      this.currentQuestion = q
      this.renderQuestion(q)
      await this.playQuestion()
      const file = await this.recordAnswer()
      if (file) q = await this.submitAnswer(file)
      // if recording failed, q stays the current question and we retry it
    }
    if (q && q.done) window.location.href = q.url
  }

  async fetchNext() {
    const res = await fetch(`/games/${this.gameIdValue}/next_question`, {
      headers: { Accept: "application/json" }
    })
    return res.json()
  }

  renderQuestion(q) {
    this.labelTarget.textContent = q.label
    this.countTarget.textContent = `Question ${q.answered + 1} / ${q.total}`
    this.buildProgress(q.answered, q.total)
    this.setStatus("Écoute la question...")
  }

  buildProgress(answered, total) {
    this.progressTarget.innerHTML = ""
    for (let i = 0; i < total; i++) {
      const seg = document.createElement("span")
      seg.className = "quiz-progress-seg"
      if (i < answered) seg.classList.add("is-done")
      if (i === answered) seg.classList.add("is-current")
      this.progressTarget.appendChild(seg)
    }
  }

  playQuestion() {
    return new Promise((resolve) => {
      const audio = this.audioTarget
      audio.src = this.currentQuestion.audio_url
      audio.onended = () => resolve()
      audio.onerror = () => resolve()
      const promise = audio.play()
      if (promise) {
        promise.catch(() => {
          // Autoplay blocked: ask for one tap, then retry (resolves on ended)
          this.setStatus("Touche l'écran pour lancer la lecture")
          const retry = () => {
            document.removeEventListener("touchend", retry)
            audio.play().catch(() => resolve())
          }
          document.addEventListener("touchend", retry)
          setTimeout(resolve, 60000) // safety net, never hang forever
        })
      } else {
        setTimeout(resolve, 60000)
      }
    })
  }

  recordAnswer() {
    return new Promise((resolve) => {
      this.resolveRecording = resolve
      this.chunks = []

      const mimeType = ["audio/mp4", "audio/webm;codecs=opus", "audio/webm"]
        .find((type) => MediaRecorder.isTypeSupported(type))
      this.mediaRecorder = new MediaRecorder(this.stream, mimeType ? { mimeType } : undefined)
      this.mediaRecorder.ondataavailable = (event) => {
        if (event.data.size > 0) this.chunks.push(event.data)
      }
      this.mediaRecorder.onstop = () => this.onRecordingStopped()
      this.mediaRecorder.start()
      this.recording = true
      this.finishBtnTarget.classList.remove("d-none")
      this.setStatus("À toi de parler...")
      this.startSilenceWatch()
    })
  }

  finish() {
    if (this.recording) this.stopRecording()
  }

  // Stops when the user stops talking (RMS below threshold for SILENCE_MS) or
  // when MAX_MS is reached. Tuned to be insensitive: iOS noise suppression
  // makes pauses between words very quiet, so we need a long silence window,
  // a higher minimum recording time, and a low loudness threshold.
  startSilenceWatch() {
    const SILENCE_MS = 3500   // silence continue requise pour couper
    const MIN_MS = 3000       // temps d'enregistrement minimum avant de pouvoir couper
    const MAX_MS = 60000      // plafond absolu
    const RMS_THRESHOLD = 0.012 // en dessous = silence (parole douce comprise)

    if (!this.audioCtx) {
      setTimeout(() => { if (this.recording) this.stopRecording() }, MAX_MS)
      return
    }

    const source = this.audioCtx.createMediaStreamSource(this.stream)
    const analyser = this.audioCtx.createAnalyser()
    analyser.fftSize = 2048
    source.connect(analyser)
    const data = new Uint8Array(analyser.fftSize)
    const startedAt = performance.now()
    let lastLoudAt = startedAt

    const check = () => {
      if (!this.recording) { source.disconnect(); return }
      analyser.getByteTimeDomainData(data)
      let sum = 0
      for (let i = 0; i < data.length; i++) {
        const v = (data[i] - 128) / 128
        sum += v * v
      }
      const rms = Math.sqrt(sum / data.length)
      const now = performance.now()
      if (rms > RMS_THRESHOLD) lastLoudAt = now
      const tooLong = now - startedAt > MAX_MS
      const silent = now - startedAt > MIN_MS && now - lastLoudAt > SILENCE_MS
      if (tooLong || silent) {
        this.stopRecording()
        return
      }
      requestAnimationFrame(check)
    }
    requestAnimationFrame(check)
  }

  stopRecording() {
    if (this.mediaRecorder && this.mediaRecorder.state !== "inactive") {
      this.mediaRecorder.stop()
    }
    this.recording = false
  }

  onRecordingStopped() {
    this.finishBtnTarget.classList.add("d-none")
    const mimeType = this.mediaRecorder.mimeType || "audio/webm"
    const blob = new Blob(this.chunks, { type: mimeType })
    const extension = mimeType.includes("mp4") ? ".m4a" : ".webm"
    const file = new File([blob], `reponse${extension}`, { type: mimeType })
    const resolve = this.resolveRecording
    this.resolveRecording = null
    if (resolve) resolve(file)
  }

  async submitAnswer(file) {
    this.setStatus("Analyse de ta réponse...")
    const formData = new FormData()
    formData.append("audio", file)
    const res = await fetch(`/games/${this.gameIdValue}/voice_answer`, {
      method: "POST",
      headers: {
        Accept: "application/json",
        "X-CSRF-Token": document.querySelector('meta[name="csrf-token"]').content
      },
      body: formData
    })
    const data = await res.json()
    if (!res.ok) {
      this.setStatus(data.error || "Erreur, on réessaie la question.")
      return this.currentQuestion // not answered yet: replay it
    }
    return data
  }

  setStatus(text) {
    this.statusTarget.textContent = text
  }

  stopStream() {
    if (this.stream) {
      this.stream.getTracks().forEach((track) => track.stop())
      this.stream = null
    }
  }
}
