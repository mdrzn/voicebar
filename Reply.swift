import Foundation

func tr(_ en: String, _ it: String) -> String {
  Locale.preferredLanguages.first?.hasPrefix("it") == true ? it : en
}

struct Reply: Identifiable {
  let source: String
  var text: String
  let id: String
  var kind = "done"

  var notice: String {
    switch kind {
    case "error": return source + tr(" reported an error.", " ha segnalato un errore.")
    case "permission": return source + tr(" needs permission.", " chiede il permesso.")
    case "input": return source + tr(" needs your input.", " aspetta una risposta.")
    default: return source + tr(" has finished.", " ha finito.")
    }
  }
}

extension Reply {
  func notice(language: String) -> String {
    let phrases = [
      "it": [
        "ha finito.", "ha segnalato un errore.", "chiede il permesso.", "aspetta una risposta.",
      ],
      "en": ["has finished.", "reported an error.", "needs permission.", "needs your input."],
      "fr": [
        "a terminé.", "a signalé une erreur.", "demande une autorisation.", "attend votre réponse.",
      ],
      "es": [
        "ha terminado.", "ha detectado un error.", "necesita permiso.", "espera tu respuesta.",
      ],
      "de": [
        "ist fertig.", "meldet einen Fehler.", "braucht eine Genehmigung.",
        "wartet auf deine Antwort.",
      ],
      "pt": ["terminou.", "encontrou um erro.", "precisa de permissão.", "aguarda uma resposta."],
    ]
    let index = ["error": 1, "permission": 2, "input": 3][kind] ?? 0
    return source + " " + (phrases[language] ?? phrases["en"]!)[index]
  }
}
