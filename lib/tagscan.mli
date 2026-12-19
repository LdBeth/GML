(* GML markup scanning (SH35-0069 Chapter 24), one line at a time. *)

type delims = { tag : char; etag : string; mcs : char }

val delims_of : Chars.t -> delims option

val is_blank : char -> bool
(** The blank X'40' only: a tab (X'05') is a character of its own (LR p.118,
    p.374). *)

val skip_blanks : string -> int -> int
val tag_name : string -> int -> int option

type found = { at : int; is_end : bool; name : string; after : int }

val tag_at : delims -> string -> int -> found option
val find_tag : delims -> string -> int -> found option

type attr = Named of string * string | Vat of string
type stop = Mcs of int | Eol | Next_tag of int | Invalid of int

type result = {
  attrs : attr list;
  stop : stop;
  invalid : string list;
  lax : string list;
}

val attributes :
  delims -> att:bool -> vat:bool -> stop:bool -> string -> int -> result

val pairs : string -> ((string * string) list, string) Stdlib.result
val last_wins : (string * 'a) list -> (string * 'a) list
val xml_name : string -> bool
