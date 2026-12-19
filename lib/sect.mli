(* Headings (.h0-.h6, .dh), table of contents (.pt, .tc), split text (.sx)
   and index (.pi, .ix) control words. *)

val heading : int -> Ctx.t -> string -> unit
val define_head : Ctx.t -> string -> unit
val put_toc : Ctx.t -> string -> unit
val toc : Ctx.t -> string -> unit
val split_text : Ctx.t -> string -> unit
val put_index : Ctx.t -> string -> unit
val index : Ctx.t -> string -> unit
