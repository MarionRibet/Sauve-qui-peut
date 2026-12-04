import { Controller } from "@hotwired/stimulus"

// Connects to data-controller="answers"
export default class extends Controller {
  static targets = ["checkbox", "submit", "success", "failure"]
  static values = { correctIds: Array }

  connect() {
    this.toggle()
  }

  toggle() {
    // Met en évidence chaque réponse cochée
    this.checkboxTargets.forEach((checkbox) => {
      checkbox.closest(".form-check")?.classList.toggle("selected", checkbox.checked)
    })

    // Le bouton "Valider" n'est actif que si au moins une réponse est cochée
    const anyChecked = this.checkboxTargets.some((checkbox) => checkbox.checked)
    this.submitTarget.disabled = !anyChecked
  }

    transformcolor(event) {
    // On empêche le formulaire de partir : on affiche d'abord la correction
    event.preventDefault()

    let hasWrong = false

    this.checkboxTargets.forEach((checkbox) => {
      const card = checkbox.closest(".form-check")
      const isCorrect = this.correctIdsValue.includes(Number(checkbox.value))

      card.classList.remove("selected")

      if (isCorrect) {
        card.classList.add("is-correct")
      } else if (checkbox.checked) {
        card.classList.add("is-wrong")
        hasWrong = true                  // le joueur a coché une mauvaise réponse
      } else {
        card.classList.add("is-dimmed")
      }
    })

    // Bloque les cartes et cache "Valider" (voir le SCSS)
    this.element.classList.add("is-validated")

    // Affiche le bon bloc
    if (hasWrong) {
      this.failureTarget.hidden = false
    } else {
      this.successTarget.hidden = false
    }
  }
}
