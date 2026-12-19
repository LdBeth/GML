(* The SCRIPT/VS per-line interpreter loop and high-level driver interface. *)

val word_names : string list

val create :
  ?include_path:string list ->
  ?sets:(string * string) list ->
  ?libs:string list ->
  ?max_go:int ->
  ?undef_tags:Ctx.undef_tags ->
  ?pass:int ->
  ?passes:int ->
  unit ->
  Ctx.t

val load_input : Ctx.t -> string -> bool
val load_profile : Ctx.t -> string -> bool
val imbed_now : Ctx.t -> string -> unit
val run : Ctx.t -> unit
val finish : Ctx.t -> Tree.node
val dump_symbols : Ctx.t -> string
val has_errors : Ctx.t -> bool
val return_code : Ctx.t -> int
