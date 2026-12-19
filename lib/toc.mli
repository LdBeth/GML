(* The table of contents (.dh, .h0-.h6, .pt, .tc). *)

type level_def = private {
  mutable tc : bool;
  mutable only : bool;
  mutable skip : bool;
  mutable indent : string;
  mutable font : string option;
  mutable dot : bool;
}

type kind = Head of int | Line | Control of string

type entry = {
  id : string;
  kind : kind;
  text : string;
  skip : bool;
  indent : string;
  font : string option;
  dot : bool;
  page : string option;
}

type t

val create : unit -> t
val def : t -> int -> level_def
val reset : t -> int -> unit

val option :
  t ->
  int ->
  string ->
  value:string option ->
  [ `Done | `Missing | `Other | `Took ]

val add : t -> ?page:string -> kind -> string -> entry
val printable : t -> entry list
val dump : t -> string list
val carried : string list -> entry list
val set_previous : t -> entry list -> unit
