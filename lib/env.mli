(* Saved environments (.sa/.re), revision codes (.rc) and separate document
   flows (.fn, .rh, .rf). *)

val save_env : Ctx.t -> string -> unit
val restore_env : Ctx.t -> string -> unit
val footnote : Ctx.t -> string -> unit
val running : string -> Ctx.t -> string -> unit
val revision : Ctx.t -> string -> unit
