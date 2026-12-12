type sym
type scope = (string, sym) Hashtbl.t
type t = { global : scope; base : scope }

val new_scope : unit -> scope
val create : unit -> t
val aux_roles : (string * string) list
val toc_name : string
val page_name : string
val file_header : string
val anchor_prefix : string
val query_prefix : string
val max_name_len : int
val is_local : string -> bool
val is_name_char : char -> bool
val valid_name : ?long:bool -> string -> bool
val norm : string -> string
val year_string : unit -> string
val date_symbols : unit -> (string * string) list
val set_in : scope -> string -> string -> unit
val se_line : ?sub:int -> string -> string -> string

type sym_c = (string * int, string * string * string) Hashtbl.t

val dump : ?pages:sym_c -> t -> string list
val file : string list -> string

(** What the operations need of the interpreter. *)
module type ENV = sig
  type env
  (** the interpreter context *)

  val table : env -> t

  val local : env -> scope
  (** the current local scope: that of the macro on top of the input stack, or
      [base] *)

  val in_macro : env -> bool
  (** is a macro the current input source (undefined locals are null only then,
      p.276) *)

  val system : env -> string -> int -> string option
  (** value of a system symbol (normalised name, with the [$]) or of one of its
      elements: the values depend on the context *)

  val query : env -> string -> string -> string
  (** [query env name v]: a reference to the plain value [v] of system symbol
      [name] by [get] (substitution, [.se x = &]), not by [defined] or
      [is_system]: the page state symbols ([&$PN], [&$LC]) are questions to the
      layout engine ([Ctx.query]); the identity for the others *)

  val clean : env -> string -> string
  (** applied to a value before [set] or [append] stores it
      ([Doc.strip_symrefs]): no value holds a deferred reference *)

  val changed : env -> string -> unit
  (** called with the (normalised) name of a global symbol after [set], [append]
      or [unset] changed it: the hint [gml:symval] for the symbols of running
      headings ([Doc.tracked]) *)
end

module Make (E : ENV) : sig
  val local : E.env -> scope
  val in_macro : E.env -> bool
  val is_system : E.env -> string -> bool
  val defined : E.env -> string -> bool
  val set : ?sub:int -> E.env -> string -> string -> (unit, string) result
  val unset : ?sub:int -> E.env -> string -> (unit, string) result
  val get : ?sub:int -> E.env -> string -> string option
  val elements : E.env -> string -> string list
  val append : E.env -> string -> string -> (unit, string) result
end

val reset_counters : t -> unit
