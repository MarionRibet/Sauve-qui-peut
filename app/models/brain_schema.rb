# Structure JSON imposée au LLM "cerveau" (mode strict d'OpenAI).
# ⚠️ À garder identique à la section FORMAT DE RÉPONSE des prompts.
module BrainSchema
  TURN = {
    name: "tour_de_jeu",
    schema: {
      type: "object",
      additionalProperties: false,
      # Ordre voulu : le modèle génère les champs dans cet ordre, il analyse
      # et décide (analyse, bilan) avant d'écrire ce qui est lu au joueur.
      required: %w[analyse bilan texte_a_dire],
      properties: {
        analyse: {
          type: "object",
          additionalProperties: false,
          required: %w[synthese_joueur etapes piege fin],
          properties: {
            synthese_joueur: { type: "string" },
            # Oblige le modèle à vérifier le déclencheur du piège à chaque tour
            piege: {
              type: "object",
              additionalProperties: false,
              required: %w[declencheur_rempli raison],
              properties: {
                declencheur_rempli: { type: "boolean" },
                raison: { type: "string" }
              }
            },
            # Oblige le modèle à vérifier la condition de fin à chaque tour
            fin: {
              type: "object",
              additionalProperties: false,
              required: %w[atteinte raison],
              properties: {
                atteinte: { type: "boolean" },
                raison: { type: "string" }
              }
            },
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
        },
        texte_a_dire: { type: "string" }
      }
    }
  }.freeze

  DEBRIEF = {
    name: "debrief",
    schema: {
      type: "object",
      additionalProperties: false,
      required: %w[conseils],
      properties: {
        # Un conseil par étape en erreur (les stats, elles, sont calculées par l'application)
        conseils: {
          type: "array",
          items: {
            type: "object",
            additionalProperties: false,
            required: %w[position conseil],
            properties: {
              position: { type: "integer" },
              conseil: { type: "string" }
            }
          }
        }
      }
    }
  }.freeze
end
