type def = {
  lines : (int * string) list;
  defined_at : Loc.t;
}

type store = (string, def) Hashtbl.t

val create : unit -> store
val find : store -> string -> def option
val define : store -> string -> at:Loc.t -> string list -> unit
val delete : store -> string -> bool

type dm =
  | Begin of string  (** [.dm name on] *)
  | End of string option  (** [.dm off]; [.dm name off] *)
  | Delete of string  (** [.dm name delete] *)
  | Lib of string  (** [.dm name lib]: from the library *)
  | Lines of string * string list  (** [.dm name /l1/l2/] *)
  | Set_line of string * int option * string  (** [.dm name(n) /line] *)
  | Delete_line of string * int  (** [.dm name(n) off] *)
  | Assign of string * int option * string
      (** [.dm name x], [.dm name(n) x]: the macro (line) into [&x] *)
  | Bad of string  (** a diagnostic *)

val set_line : store -> string -> at:Loc.t -> int option -> string -> unit
val delete_line : store -> string -> int -> bool
val value : store -> string -> int option -> sep:string -> string option
val parse_dm : string -> dm
val tokens : string -> string list

val quoted : string -> int -> string * int

val bind_args_list : Symbols.scope -> string -> string list -> unit
val bind_args : Symbols.scope -> string -> unit
