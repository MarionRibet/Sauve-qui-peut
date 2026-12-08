# Structure JSON imposée au LLM "cerveau" (mode strict d'OpenAI).
# ⚠️ À garder identique à la section FORMAT DE RÉPONSE des prompts.
module BrainSchema
  TURN = {
    name: "tour_de_jeu",
    schema: {
      type: "object",
      additionalProperties: false,
      required: %w[texte_a_dire analyse bilan],
      properties: {
        texte_a_dire: { type: "string" },
        analyse: {
          type: "object",
          additionalProperties: false,
          required: %w[synthese_joueur etapes],
          properties: {
            synthese_joueur: { type: "string" },
            etapes: {
              type: "array",
              items: {
                type: "object",
                additionalProperties: false,
                required: %w[position resultat commentaire],
                properties: {
                  position: { type: "integer" },
                  resultat: { type: "string", enum: %w[validee partiel insuffisant non_conforme erreur_critique manquee] },
                  commentaire: { type: "string" }
                }
              }
            }
          }
        },
        bilan: {
          type: "object",
          additionalProperties: false,
          required: %w[validees manquees question erreurs piege_declenche incident fin_partie],
          properties: {
            validees: { type: "array", items: { type: "integer" } },
            manquees: { type: "array", items: { type: "integer" } },
            question: {
              anyOf: [
                { type: "null" },
                {
                  type: "object",
                  additionalProperties: false,
                  required: %w[position type],
                  properties: {
                    position: { type: "integer" },
                    type: { type: "string", enum: %w[orientation relance_1 relance_2 relance_3] }
                  }
                }
              ]
            },
            erreurs: {
              type: "array",
              items: {
                type: "object",
                additionalProperties: false,
                required: %w[position type detail],
                properties: {
                  position: { type: "integer" },
                  type: { type: "string", enum: %w[critique non_conforme ordre] },
                  detail: { type: "string" }
                }
              }
            },
            piege_declenche: { type: "boolean" },
            incident: { type: "string", enum: %w[aucun hors_sujet manipulation vraie_urgence detresse arret_demande] },
            fin_partie: { type: "boolean" }
          }
        }
      }
    }
  }.freeze

  DEBRIEF = {
    name: "debrief",
    schema: {
      type: "object",
      additionalProperties: false,
      required: %w[debrief],
      properties: { debrief: { type: "string" } }
    }
  }.freeze
end
