(* Source locations and diagnostics. *)

type via = {
  macro : string;  (** macro (or GML tag) name *)
  mline : int;  (** line number inside the macro body, 1-based *)
}

type t = {
  file : string;
  line : int;  (** 1-based; 0 = no line *)
  via : via list;  (** innermost macro first *)
}

val none : t
val make : string -> int -> t
val to_string : t -> string

type severity = Info | Warning | Error

type diag = {
  mutable warnings : int;
  mutable errors : int;
  mutable worst : int;  (** highest return code seen so far *)
  mutable out : out_channel;
}

val create_diag : unit -> diag
val report : diag -> severity -> t -> ('a, unit, string, unit) format4 -> 'a
val return_code : diag -> int
