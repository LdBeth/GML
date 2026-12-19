(* The line-driven input stack of files, macro invocations and synthetic lines. *)

type file_frame = private {
  id : int;
  path : string;
  lines : string array;
  mutable idx : int;
  mutable labels : (string, int) Hashtbl.t option;
  mutable fcond : bool option;
}

type piece = { had_text : bool; eol : bool }
type kind = Source | Split of bool | Residual of piece
type lines_frame
type t

val create : ?max_depth:int -> string list -> t
val macro_depth : t -> int
val read_file : string -> (string array, string) result
val imbed : t -> string -> (int, string) result
val push_file_at : t -> string -> string array -> int -> unit
val current_file : t -> file_frame option
val append : t -> string -> (unit, string) result
val end_file : ?close:bool -> t -> file_frame option
val push_back : t -> ?kind:kind -> string -> Loc.t -> unit
val push_back_list : t -> (string * Loc.t * kind) list -> unit
val push_lines : ?kind:kind -> t -> (string * Loc.t) list -> unit
val push_residual : t -> string -> Loc.t -> piece -> lines_frame
val read_residual : ?remove:bool -> lines_frame -> string option
val prepend_residual : lines_frame -> string -> bool

val push_macro :
  t ->
  name:string ->
  lines:(unit -> (int * string) array) ->
  called_from:Loc.t ->
  scope:Symbols.scope ->
  unit

val clear : t -> unit
val next_line : t -> (string * Loc.t * kind) option
val peek_in_frame : t -> (string * Loc.t) option
val current_frame_id : t -> int
val frame_ids : t -> int list
val current_scope : t -> Symbols.scope option
val in_macro : t -> bool
val current_lnum : t -> int option
val cond : t -> bool option
val set_cond : t -> bool option -> unit
val end_macro : t -> string option

val goto :
  t -> label_of:(string -> string option) -> string -> (unit, string) result
