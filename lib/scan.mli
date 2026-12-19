(* Low-level character, word, quote and delimiter scanning shared across
   line classification, expression parsing, macro definitions and GML
   tag scanning. *)

val is_space : char -> bool
(** Ordinary DCF blank (X'40', [' ']); excludes tab (X'05'). *)

val is_blank : char -> bool
(** Space or horizontal tab ([' '] or ['\t']). *)

val skip_spaces : string -> int -> int
(** Index of the first non-[' '] byte at or after [i] (or [max i (length s)]).
*)

val skip_blanks : string -> int -> int
(** Index of the first byte that is neither [' '] nor ['\t'] at or after [i]. *)

val drop_space : string -> string
(** [s] without one leading [' '], if present. *)

val words : string -> string list
(** Non-empty [' ']-separated words of [s]. *)

val first_word : string -> string * string
(** The first [' ']-delimited word of trimmed [s], and the trimmed remainder. *)

val after_word : string -> string
(** Everything in [s] after its first blank-delimited word and one separating
    blank. *)

val close_quote : string -> int -> int
(** Given opening quote [s.[i]], the index of its matching closing quote
    (doubled quotes inside do not close it), or [String.length s] if
    unterminated. *)

val quoted_opt : string -> int -> (string * int) option
(** Given opening quote [s.[i]], its unescaped contents (doubled quotes
    collapsed to one) and the index after the closing quote, or [None] if
    unterminated. *)

val quoted : string -> int -> string * int
(** Like {!quoted_opt}, but an unterminated string runs to the end of [s] and
    returns [(contents, String.length s)]. *)

val strip_delimited : string -> char * string
(** Given non-empty [s], takes [d = s.[0]] as delimiter and returns [(d, body)]
    with the leading [d] and at most one final [d] removed. *)
