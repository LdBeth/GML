(* Definable special characters (.dc) and internal PUA span markers. *)

type t = {
  mutable cw_ind : char;  (** control word indicator, '.' *)
  mutable cw_sep : char option;  (** control word separator, ';' *)
  mutable gml_delim : char option;  (** GML tag delimiter, ':' *)
  mutable gml_end : string;  (** GML end-tag delimiter, "::" *)
  mutable mcs : char;  (** markup/content separator, '.' *)
  mutable symbol : char;  (** symbol substitution char, '&' *)
  mutable cont : char option;  (** continuation character ([.dc cont c]) *)
  mutable asep : string;  (** array separator ([.dc asep]) *)
  mutable rb : string;  (** required blank ([.dc rb], [&$RB]), in UTF-8 *)
  mutable ps : char;  (** page number symbol ([.dc ps], [&$PS]) *)
}

val create : unit -> t
val is_tag_char : char -> bool
val valid_gml_char : char -> bool
val valid_gml_delim : char -> bool

(* ---- text variable (.dv) plane-15 marks --------------------------------- *)

val dv_mark : int -> string
val dv_end : string
val dv_char : string -> int -> (int * int) option
val dv_skip : string -> int -> int
val dv_plain : string -> string

(* ---- deferred symbol reference (running headings) plane-16 marks -------- *)

val sr_mark : int -> string
val sr_end : string
val sr_char : string -> int -> (int * int) option
val sr_find_end : string -> int -> int
val has_sr : string -> bool
