(* Coupling files (.sym and .gmlaux) of the multi-pass formatting model. *)

val header : string
val tex_name : string -> string
val enc : string -> string
val query_name : string -> string
val anchor_name : string -> string
val load_symbols : Ctx.t -> string -> unit
val load : Ctx.t -> string -> unit
val resolve_pages : Ctx.t -> unit
