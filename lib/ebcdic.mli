(* EBCDIC code page 037 translation. *)

val to_unicode : int -> int
(** The Unicode code point of EBCDIC code [c] (0-255). *)

val utf8 : int -> string
(** EBCDIC code [c] as a UTF-8 string. *)

val of_hex : string -> int option
(** Two hexadecimal digits, the EBCDIC code they write. *)

val ascii : int -> char option
(** EBCDIC code [c] as one byte, if it is an ASCII character. *)
