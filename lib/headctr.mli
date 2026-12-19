(* The head-level counter (.gs hctr, .dh n num). *)

type style = Arabic | Upper | Lower
type t

val levels : int
val create : unit -> t
val reset : t -> unit
val position : string -> (int * style) option
val parts : t -> int -> string list
val number : t -> int -> string
val step : t -> int -> unit
val set : t -> (int * style) list -> unit
