import { Controller } from "@hotwired/stimulus"

// Connects to data-controller="answers"
export default class extends Controller {
  static targets = ["checkbox", "submit"]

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
}
