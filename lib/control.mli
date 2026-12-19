(* Native programmable, file, conditional and macro control words. *)

val check_name : Ctx.t -> string -> string -> (unit -> unit) -> unit
val word_of : Line.control -> string * string
val cs_ignoring : Ctx.t -> bool
val end_capture : Ctx.t -> Ctx.capture -> unit
val invoke_in : Ctx.t -> string -> Macro.def -> Symbols.scope -> unit
val invoke : Ctx.t -> string -> Macro.def -> string -> unit
val names : string list
val install : Ctx.t -> unit
