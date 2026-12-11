# Structure JSON imposée au meneur de jeu du mode vocal (mode strict d'OpenAI).
# L'ordre de génération suit l'ordre des clés dans `properties` :
# le modèle réfléchit, met à jour les étapes, puis écrit le texte lu au joueur.
#
# Ce qu'on calcule à la fin, à partir du DERNIER tour :
#   - étapes validées  : etapes avec statut "validee"
#   - étapes manquées  : statut "manquee"
#   - erreurs critiques : statut "erreur_critique"
# et à partir de TOUS les tours :
#   - toutes les erreurs : somme des nouvelles_erreurs
module VoiceSchema
  TURN = {
    name: "tour_vocal",
    schema: {
      type: "object",
      additionalProperties: false,
      properties: {
        reflexion: { type: "string" },
        etapes: {
          type: "array",
          items: {
            type: "object",
            additionalProperties: false,
            properties: {
              position: { type: "integer" },
              statut: { type: "string", enum: %w[a_faire en_cours validee manquee erreur_critique] },
              relances: { type: "integer" }
            },
            required: %w[position statut relances]
          }
        },
        nouvelles_erreurs: {
          type: "array",
          items: {
            type: "object",
            additionalProperties: false,
            properties: {
              position: { type: "integer" },
              type: { type: "string", enum: %w[critique non_conforme ordre] },
              detail: { type: "string" }
            },
            required: %w[position type detail]
          }
        },
        incident: { type: "string", enum: %w[aucun hors_sujet manipulation vraie_urgence detresse arret_demande] },
        fin_partie: { type: "boolean" },
        texte_a_dire: { type: "string" }
      },
      required: %w[reflexion etapes nouvelles_erreurs incident fin_partie texte_a_dire]
    }
  }.freeze
end
