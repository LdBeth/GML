(* Classification of one input line, and the control word separator rule. *)

type control = {
  name : string;
  quoted : bool;
  args : string;
  long : string option;
  long_args : string;
}

type t =
  | Comment of string
  | Label of string * string
  | Control of control
  | Text of string

val is_name_char : char -> bool
val max_macro_name : int
val classify : Chars.t -> string -> t
val label_of : Chars.t -> string -> string option
val drop_blank : string -> string
val operands : control -> string
val dcf_names : string list
val index_sep : string -> int -> char -> int option
val split_on : char -> string -> string list

val split :
  Chars.t -> is_cw:(string -> bool) -> string -> string * string option
