(* The interpreter context and subsystem states. *)

type mode = Raw | Force_subst | Split of bool | Residual of Input.piece
type rules = { att : bool; vat : bool; stop : bool; msg : bool; elem : bool }

type assoc = {
  apf : string option;
  arules : string list;
  endapf : string option;
  endrules : string list;
}

type tag_scan = Tags_off | Tags_on | Tags_onno
type undef_tags = Undef_text | Undef_element | Undef_error
type capture = { cname : string; mutable cbody : string list; cfrom : Loc.t }
type rc_def = { rchar : string; rfont : string option }

type rc = {
  defs : (int * rc_def) list;
  stack : int list;
  adjust_left : string;
  adjust_right : string;
  rc_align : string;
}

val rc_adjust_default : string

type fmt = {
  mutable left : Units.sum;
  mutable left_tmp : Units.sum option;
  mutable right : Units.sum;
  mutable right_tmp : Units.sum option;
  mutable offset : Units.sum;
  mutable ll : Units.sum option;
  mutable fill : bool;
  mutable align : string;
  mutable overdraw : string;
  mutable fonts : string list;
  mutable hyph : bool;
  mutable rc : rc;
}

val initial_fmt : unit -> fmt
val copy_fmt : fmt -> fmt
val margin : Units.sum -> Units.sum option -> Units.sum
val mode_attrs : fmt -> Tree.attrs

type saved = {
  env : string;
  sfmt : fmt;
  str : (int, string) Hashtbl.t;
  schars : Chars.t;
  slines : (string * int option) list;
}

type cs_entry = { section : int; ignored : bool; cs_from : Loc.t }

type subst_state = {
  mutable on : bool;
  mutable lines : int;
  mutable line_substituted : bool;
}

type cs_state = {
  modes : (int, bool) Hashtbl.t;
  mutable open_ : cs_entry list;
  mutable frames : int list;
}

type macro_state = {
  store : Macro.store;
  mutable ms_on : bool;
  mutable capture : capture option;
  mutable max_depth : int;
  mutable go_count : int;
  mutable max_go : int;
}

type gml_state = {
  mutable tag_scan : tag_scan;
  mutable tag_rules : rules;
  mutable end_rules : rules;
  mutable gs_prefix : string option * string option;
  assocs : (string, assoc) Hashtbl.t;
  mutable undef_tags : undef_tags;
  mutable attrs : (string * string) list;
  mutable residual : Input.lines_frame option;
  mutable last_tag : string;
  mutable last_tagd : string;
}

type lib_state = {
  mutable dirs : string list;
  mutable mac : bool;
  mutable sym : bool;
  members : (string, string array option) Hashtbl.t;
}

type pass_state = {
  mutable current : int;
  mutable total : int;
  query_files : (string, int) Hashtbl.t;
  query_lines : (string, int) Hashtbl.t;
  mutable page_query : (string -> string option) option;
  mutable line_queries : (string * string * string) list;
  page_syms : Symbols.sym_c;
  mutable page_of : string -> string option;
  mutable coupling : bool;
}

type t = {
  chars : Chars.t;
  input : Input.t;
  doc : Doc.t;
  diag : Loc.diag;
  include_path : string list;
  mutable sets : (string * string) list;
  mutable sys_sets : (string * string) list;
  words : (string, word) Hashtbl.t;
  mutable loc : Loc.t;
  syms : Symbols.t;
  mutable ret : int;
  mutable profile_id : int;
  mutable epifile : (string * string array * int) option;
  warned : (string, unit) Hashtbl.t;
  mutable literal : int;
  fmt : fmt;
  mutable saved : saved list;
  hctr : Headctr.t;
  dh_num : (int, unit) Hashtbl.t;
  toc : Toc.t;
  subst : subst_state;
  cs : cs_state;
  mac : macro_state;
  gml : gml_state;
  lib : lib_state;
  pass : pass_state;
  mutable process : t -> mode -> string -> unit;
  mutable symval : t -> string -> unit;
}

and word = { run : t -> string -> unit }

val char_value : char option -> string

module Sym : sig
  val local : t -> Symbols.scope
  val in_macro : t -> bool
  val is_system : t -> string -> bool
  val defined : t -> string -> bool
  val set : ?sub:int -> t -> string -> string -> (unit, string) result
  val unset : ?sub:int -> t -> string -> (unit, string) result
  val get : ?sub:int -> t -> string -> string option
  val elements : t -> string -> string list
  val append : t -> string -> string -> (unit, string) result
end

val create : ?include_path:string list -> unit -> t
val register : t -> string -> (t -> string -> unit) -> unit
val info : t -> ('a, unit, string, unit) format4 -> 'a
val warn : t -> ('a, unit, string, unit) format4 -> 'a
val error : t -> ('a, unit, string, unit) format4 -> 'a
val error_at : t -> Loc.t -> ('a, unit, string, unit) format4 -> 'a
val type_line : t -> string -> unit
val warn_once : t -> string -> ('a, unit, string, unit) format4 -> 'a
val push_text : t -> string -> unit
val emit_hint : t -> string -> brk:bool -> Tree.attrs -> unit
val sync_mute : t -> unit
val stop : t -> unit
val abort : t -> unit
val cond : t -> bool option
val set_cond : t -> bool option -> unit
val macro_of : t -> Line.control -> (string * Macro.def * string) option
val is_cw_name : t -> string -> bool
