(* Space units (SH35-0069 p.44-46; LR p.58, Table 6). *)

type axis = Horizontal | Vertical

type v = { h : int; unit : string }
(** A dimension: [h] hundredths of [unit]. *)

type operand = {
  sign : char option;  (** ['+'] or ['-'] if relative *)
  value : v;  (** magnitude (non-negative) *)
}

type size =
  | Absolute of (int * int)  (** num/den inch *)
  | Device of (int * int)  (** a device unit; EXT: num/den inch *)
  | Relative of string * (int * int)
      (** relative to the first; EXT: num/den inch *)

type def = {
  name : string;
  axis : axis option;
  default : axis option;
  suffixes : string list;
  compound : char option;
  whole : bool;
  size : size;
}

val units : def list
val parse : axis -> string -> (operand, string) result
val show : int -> string
val show_operand : operand -> string
val signed : operand -> int

type sum = (string * int) list

val zero : sum
val add : sum -> string -> int -> sum
val apply : sum -> operand -> sum
val attrs : default:string -> string -> sum -> (string * string) list
val token : v -> string
val tokens : string -> string list
val norm : axis -> string -> string
val figure_spaces : sum -> int
val device_units : axis -> string -> int option
