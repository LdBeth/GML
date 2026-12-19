(* Canonical XML serializer. *)

val ns_uri : string
val document : Tree.node -> string
val data_file : ?comment:string -> Tree.node -> string
