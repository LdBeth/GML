(* Expressions: the right-hand side of [.se] and the conditions of [.if]. *)

val parse_int : string -> int option
val is_blank : char -> bool
val qstring : string -> string

val se_value :
  ?sub:(string -> string) ->
  ?warn:(string -> unit) ->
  string ->
  (string, string) result

val condition :
  ?sub:(string -> string) -> string -> (bool * string, string) result
