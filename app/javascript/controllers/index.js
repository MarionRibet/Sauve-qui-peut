// Import and register all your controllers from the importmap via controllers/**/*_controller
import { application } from "controllers/application"
import { eagerLoadControllersFrom } from "@hotwired/stimulus-loading"
eagerLoadControllersFrom("controllers", application)

import ScenarioSelectorController from "./scenario_selector_controller"

application.register(
  "scenario-selector",
  ScenarioSelectorController
)
