import { Controller } from "@hotwired/stimulus"

// Lit à voix haute la dernière réplique de l'IA dès que la page s'affiche
export default class extends Controller {
  static values = { url: String }

  // Appelé automatiquement quand l'élément apparaît dans la page
  connect() {
    this.play()
  }

  // Appelé quand on quitte la page : on coupe le son
  disconnect() {
    this.audio?.pause()
  }

  play() {
    if (!this.urlValue) return

    this.audio?.pause()                     // évite deux voix en même temps
    this.audio = new Audio(this.urlValue)   // le navigateur va chercher le mp3 sur la route speech
    this.audio.play().catch(() => {
      // Lecture automatique bloquée par le navigateur : le bouton « Réécouter » prend le relais
    })
  }
}
