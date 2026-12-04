import { Controller } from "@hotwired/stimulus"

// Vocal quiz mode (manual): plays the question read aloud by Mistral TTS
// (served by /questions/:id/audio), records the user's spoken answer with
// MediaRecorder, and submits the audio file through a regular multipart form.
export default class extends Controller {
  static targets = [
    "speak", "speakIcon", "speakLabel", "questionAudio",
    "record", "recordLabel", "fileInput", "playback", "submit", "status", "form"
  ]

  connect() {
    this.chunks = []
    this.mediaRecorder = null
    this.stream = null
    this.recording = false

    this.questionAudioTarget.onplay = () => this.updateSpeakUI(true)
    this.questionAudioTarget.onpause = () => this.updateSpeakUI(false)
    this.questionAudioTarget.onended = () => this.updateSpeakUI(false)
    this.questionAudioTarget.onerror = () => {
      this.statusTarget.textContent = "La lecture de la question a échoué."
      this.updateSpeakUI(false)
    }
  }

  disconnect() {
    this.stopStream()
    this.questionAudioTarget.pause()
  }

  // Play/pause the TTS audio of the question (must run in the tap gesture so
  // iOS Safari allows playback)
  toggleQuestionAudio() {
    const audio = this.questionAudioTarget
    if (audio.paused || audio.ended) {
      audio.currentTime = 0
      const promise = audio.play()
      if (promise) {
        promise.catch(() => {
          this.statusTarget.textContent = "Impossible de lire la question, réessaie."
        })
      }
    } else {
      audio.pause()
    }
  }

  updateSpeakUI(playing) {
    this.speakIconTarget.classList.toggle("fa-volume-high", !playing)
    this.speakIconTarget.classList.toggle("fa-pause", playing)
    this.speakLabelTarget.textContent = playing ? "Mettre en pause" : "Écouter la question"
  }

  async toggleRecord() {
    if (this.recording) {
      this.stopRecording()
      return
    }

    if (!navigator.mediaDevices?.getUserMedia || typeof MediaRecorder === "undefined") {
      this.statusTarget.textContent = "L'enregistrement audio n'est pas disponible sur ce navigateur."
      return
    }

    try {
      this.stream = await navigator.mediaDevices.getUserMedia({ audio: true })
    } catch (error) {
      this.statusTarget.textContent = "Micro inaccessible : autorise l'accès au micro dans ton navigateur."
      return
    }

    const mimeType = ["audio/mp4", "audio/webm;codecs=opus", "audio/webm"]
      .find((type) => MediaRecorder.isTypeSupported(type))

    this.mediaRecorder = new MediaRecorder(this.stream, mimeType ? { mimeType } : undefined)
    this.chunks = []
    this.mediaRecorder.ondataavailable = (event) => {
      if (event.data.size > 0) this.chunks.push(event.data)
    }
    this.mediaRecorder.onstop = () => this.onRecordingStopped()
    this.mediaRecorder.start()
    this.recording = true
    this.updateRecordUI()
  }

  stopRecording() {
    if (this.mediaRecorder && this.mediaRecorder.state !== "inactive") {
      this.mediaRecorder.stop()
    }
    this.recording = false
    this.updateRecordUI()
  }

  onRecordingStopped() {
    const mimeType = this.mediaRecorder.mimeType || "audio/webm"
    const blob = new Blob(this.chunks, { type: mimeType })
    const extension = mimeType.includes("mp4") ? ".m4a" : ".webm"
    const file = new File([blob], `reponse${extension}`, { type: mimeType })

    // Put the recorded blob into the hidden file input so the normal form
    // submission uploads it.
    const dataTransfer = new DataTransfer()
    dataTransfer.items.add(file)
    this.fileInputTarget.files = dataTransfer.files

    this.playbackTarget.src = URL.createObjectURL(blob)
    this.playbackTarget.classList.remove("d-none")
    this.submitTarget.disabled = false
    this.statusTarget.textContent = "Enregistrement prêt, tu peux réécouter puis valider."
    this.stopStream()
  }

  updateRecordUI() {
    this.recordTarget.classList.toggle("is-recording", this.recording)
    this.recordLabelTarget.textContent = this.recording ? "Arrêter l'enregistrement" : "Enregistrer ma réponse"
    if (this.recording) {
      this.statusTarget.textContent = "J'écoute... parle, puis appuie à nouveau pour arrêter."
    }
  }

  stopStream() {
    if (this.stream) {
      this.stream.getTracks().forEach((track) => track.stop())
      this.stream = null
    }
  }
}
