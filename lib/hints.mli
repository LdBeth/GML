(* Formatting control words -> hints, and the master hint word table. *)

type brk = Node.brk = Yes | No | Varies | Not_a_hint

type row = {
  name : string;
  brk : brk;
  grammar : string;
  puts : (Node.t * brk option) list;
  run : Ctx.t -> string -> unit;
}

val table : row list
val names : string list
val install : Ctx.t -> unit
val implicit : Ctx.t -> string -> string -> unit
