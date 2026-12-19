(* GML tag scanning in text lines, APF dispatch, and [.gs]/[.aa] control words. *)

val text : Ctx.t -> plain:bool -> Input.piece -> string -> unit
val names : string list
val install : Ctx.t -> unit
