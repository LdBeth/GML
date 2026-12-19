(* Symbol and macro libraries (SH35-0069 p.239-240, p.281-283). *)

val member_name : string -> string
val load_macro : Ctx.t -> string -> Macro.def option
val find_macro : Ctx.t -> string -> Macro.def option
val load_symbol : Ctx.t -> string -> bool
val resolve_symbol : Ctx.t -> string -> bool
