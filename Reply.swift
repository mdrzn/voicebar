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
