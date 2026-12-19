(* Document builder: turns element, text, scope and hint events into a [Tree.node]. *)

type display = Unspecified | Inline | Block

type model = {
  closes : string list;
  closedby : string list;
  empty : bool;
  display : display;
  eol : bool;
  noid : bool;
}

val default_model : model

type scope = private {
  word : string;
  first : Tree.attrs;
  rest : Tree.attrs;
  mutable remaining : int option;
  mutable started : bool;
}

val lines_node : Node.t
val dv_node : Node.t

type t

val create : unit -> t

val configure :
  t ->
  page_symbol:(unit -> char option) ->
  report:(string -> unit) ->
  here:(unit -> string) ->
  unit

val muted : t -> bool
val set_muted : t -> bool -> unit

(* ---- line scopes -------------------------------------------------------- *)

val make_scope :
  word:string -> n:string -> brk:bool -> Tree.attrs -> int option -> scope

val active_scopes : t -> scope list
val close_scope : t -> string -> bool
val open_scope : t -> scope -> unit

(* ---- element models ----------------------------------------------------- *)

val define_model : t -> string -> model -> unit
val has_model : t -> string -> bool
val closable : t -> string -> bool

(* ---- elements ----------------------------------------------------------- *)

val open_elements : t -> string list
val is_open : t -> string -> bool
val in_running : t -> bool
val tr_table : t -> (int, string) Hashtbl.t
val start_running : t -> unit
val current : t -> string option

val start_element :
  ?eol:bool -> ?provisional:bool -> t -> string -> Tree.attrs -> unit

type end_result = Closed of string list | Not_open | Mismatch of string

val end_element : ?force:bool -> t -> string -> end_result
val set_attr : t -> string -> string -> bool

(* ---- text variables and deferred symbol references ---------------------- *)

val define_variable : t -> Tree.attrs -> string -> string
val symref : t -> string -> string -> string
val strip_symrefs : t -> string -> string
val tracked : t -> string -> bool
val dvar_text : t -> string -> string
val output_text : t -> string -> string
val field_text : t -> string -> string

(* ---- content and hints -------------------------------------------------- *)

val text : t -> string -> unit
val end_line : t -> unit
val text_inline : t -> string -> unit
val join_previous : t -> unit
val cancel_continuation : t -> unit
val hint : t -> string -> Tree.attrs -> unit
val emit_hint : t -> string -> brk:bool -> Tree.attrs -> unit
val raw : t -> string -> string -> unit
val finish : t -> Tree.node * string list
