import { Controller } from "@hotwired/stimulus"

// Un seul lecteur audio pour toute la page, gardé même quand Turbo remplace le bloc.
// Safari iPhone n'autorise la lecture automatique que sur un lecteur déjà
// « débloqué » par un tap de l'utilisateur : on le débloque quand il appuie sur le micro.
const audio = new Audio()
const SILENCE = "data:audio/wav;base64,UklGRiQAAABXQVZFZm10IBAAAAABAAEAQB8AAEAfAAABAAgAZGF0YQAAAAA="
let unlocked = false

// Lit à voix haute la dernière réplique de l'IA dès que la page s'affiche,
// et alterne entre le texte (pendant que ça parle) et les étapes (au tour de l'utilisateur)
export default class extends Controller {
  static targets = ["reply", "steps", "label", "icon", "avatar"]
  static values = { url: String, autoplay: { type: Boolean, default: true } }

  // Appelé automatiquement quand l'élément apparaît dans la page
  connect() {
    // On écoute le lecteur partagé. Le « signal » permet de tout débrancher d'un coup au disconnect
    this.listeners = new AbortController()
    const options = { signal: this.listeners.signal }

    // Le son démarre : on montre le texte lu
    audio.addEventListener("playing", () => this.showReply(), options)
    // Le son s'arrête (fin, pause ou erreur) : c'est au tour de l'utilisateur
    audio.addEventListener("ended", () => this.showSteps(), options)
    audio.addEventListener("pause", () => this.showSteps(), options)
    // La voix n'a pas pu être générée (ex. : texte bloqué par la modération de Mistral) :
    // on affiche quand même la réplique, comme si le narrateur la lisait
    audio.addEventListener("error", () => this.showReply(), options)

    // Pas de lecture automatique quand on revient relire le debrief d'une partie terminée
    if (this.autoplayValue) this.play()
  }

  // Appelé quand le bloc est retiré (nouvelle réponse ou on quitte la page)
  disconnect() {
    this.listeners.abort()                       // ce bloc n'écoute plus le lecteur
    if (this.isMine()) audio.pause()             // on ne coupe que sa propre réplique
  }

  // Bouton « Réécouter / Arrêter » : arrête si ça parle, relance sinon
  toggle() {
    if (this.isPlaying()) {
      audio.pause()   // déclenche l'événement « pause », donc showSteps()
    } else {
      this.play()     // ça ne parle pas → on relance
    }
  }

  // Appelé quand l'utilisateur appuie sur le micro : on coupe le narrateur
  // et on profite de ce tap pour débloquer le son sur iPhone
  stop() {
    if (this.isPlaying()) audio.pause()
    this.unlock()
    this.setAvatar("listening")
  }

  // Change l'état de l'avatar : le CSS affiche l'image qui correspond
  setAvatar(state) {
    if (this.hasAvatarTarget) this.avatarTarget.dataset.state = state
  }

  // Joue un son silencieux pendant le tap : Safari autorisera ensuite ce lecteur à jouer seul
  unlock() {
    if (unlocked) return
    audio.src = SILENCE
    audio.play().then(() => { unlocked = true }).catch(() => {})
  }

  isPlaying() {
    return !audio.paused && !audio.ended && this.isMine()
  }

  // Le lecteur est-il en train de lire la réplique de ce bloc-ci ?
  isMine() {
    return this.urlValue && audio.src.endsWith(this.urlValue)
  }

  play() {
    if (!this.urlValue) return

    audio.pause()                // évite deux voix en même temps
    audio.src = this.urlValue    // le navigateur va chercher le mp3 sur la route speech
    audio.play().catch((erreur) => {
      if (erreur.name === "NotAllowedError") {
        // Lecture automatique bloquée par le navigateur : on montre les étapes,
        // le bouton « Réécouter » prend le relais
        this.showSteps()
      } else if (erreur.name === "NotSupportedError") {
        // La voix n'a pas pu être chargée (erreur 500, modération…) :
        // on affiche quand même la réplique
        this.showReply()
      }
      // Autre cas (AbortError) : la lecture a été interrompue exprès
      // (micro, nouvelle réplique) → on ne touche à rien
    })
  }

  showReply() {
    if (this.hasReplyTarget) this.replyTarget.hidden = false
    if (this.hasStepsTarget) this.stepsTarget.hidden = true
    this.updateButton("Arrêter", "fa-stop")
    this.setAvatar("talking")
  }

  showSteps() {
    if (this.hasReplyTarget) this.replyTarget.hidden = true
    if (this.hasStepsTarget) this.stepsTarget.hidden = false
    this.updateButton("Réécouter", "fa-volume-high")
    this.setAvatar("idle")
  }

  // Change le texte et l'icône du bouton selon l'état
  updateButton(text, icon) {
    if (this.hasLabelTarget) this.labelTarget.textContent = text
    if (this.hasIconTarget) this.iconTarget.className = `fa-solid ${icon}`
  }
}
