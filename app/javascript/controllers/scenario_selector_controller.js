import { Controller } from "@hotwired/stimulus"

export default class extends Controller {

  static targets = [
    "card",
    "cardsLink",
    "voiceLink",
    "container"
  ]

  select(event) {
    const selectedCard = event.currentTarget
    const scenarioId = selectedCard.dataset.scenarioId

    this.cardTargets.forEach((card) => {
      card.classList.remove("selected")
    })

    selectedCard.classList.add("selected")

    this.cardsLinkTarget.href = `/scenarios/${scenarioId}?mode=cards`
    this.voiceLinkTarget.href = `/scenarios/${scenarioId}?mode=voice`

    this.cardsLinkTarget.classList.remove("disabled")
    this.voiceLinkTarget.classList.remove("disabled")
  }

  scrollLeft() {
    this.containerTarget.scrollBy({
      left: -180,
      behavior: "smooth"
    })
  }

  scrollRight() {
    this.containerTarget.scrollBy({
      left: 180,
      behavior: "smooth"
    })
  }

}
