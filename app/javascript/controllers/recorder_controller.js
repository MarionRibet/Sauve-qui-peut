import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["input", "button", "label"]

  async toggle() {
    if (this.recorder?.state === "recording") {
      this.recorder.stop()
      return
    }

    const stream = await navigator.mediaDevices.getUserMedia({ audio: true })
    this.recorder = new MediaRecorder(stream)
    const chunks = []

    this.recorder.ondataavailable = (event) => chunks.push(event.data)
    this.recorder.onstop = () => {
      stream.getTracks().forEach((track) => track.stop())        // éteint le micro
      this.buttonTarget.classList.remove("is-recording")

      // On transforme l'audio en fichier et on le met dans le champ caché
      const file = new File(chunks, "reponse.webm", { type: this.recorder.mimeType })
      const dataTransfer = new DataTransfer()
      dataTransfer.items.add(file)
      this.inputTarget.files = dataTransfer.files

      this.labelTarget.textContent = "Je réfléchis…"
      this.buttonTarget.disabled = true
      this.element.requestSubmit()   // on envoie le formulaire, comme un clic sur « Valider »
    }

    this.recorder.start()
    this.buttonTarget.classList.add("is-recording")
  }
}
