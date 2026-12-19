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
(** [dv_mark n], [1 <= n <= mark_max] (0 is [dv_end]). *)

val mark_max : int
(** The largest number a plane-15 or plane-16 mark may carry. *)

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

(* ---- characters of a value ---------------------------------------------- *)

val text_length : string -> int
(** The number of characters (Unicode scalar values; an invalid byte is one) of
    a value, the plane-15 and plane-16 marks not counted. *)

val text_sub : string -> int -> int -> string
(** [text_sub s start len]: the [len] characters from character [start] (from
    0), keeping the marks inside, reopening the spans the slice starts inside
    and closing those it ends inside. *)

val text_index : string -> string -> int
(** [text_index h nd]: the character position (from 1) of [nd] in [h], marks not
    counted; 0 if [nd] is null or absent. *)

(* ---- input -------------------------------------------------------------- *)

val scrub : string -> string
(** The text with the code points reserved for the marks (U+E000 .. U+E003,
    planes 15 and 16) replaced by U+FFFD, so that input cannot pose as a mark.
*)
