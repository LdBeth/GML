(* Canonical gml:* node declarations and formatting state properties. *)

type brk = Yes | No | Varies | Not_a_hint
type tier = Block | Inline
type property = { prop : string; tier : tier; initial : string }
type cls = Event | State of { sets : property list; conditional : bool }
type kind = Root | Element | Scope | Hint of cls | Raw
type t = { name : string; kind : kind }

val qname : t -> string

module P : sig
  val initial_fill : bool
  val initial_hyph : bool
  val in_ : property
  val ir : property
  val of_ : property
  val ll : property
  val fill : property
  val align : property
  val overdraw : property
  val tp : property
  val tb : property
  val ls : property
  val wz : property
  val bc : property
  val font : property
  val hy : property
  val ws : property
  val es : property
  val sb : property
  val ud : property
  val rc : property
  val all : property list
end

module N : sig
  val doc : t
  val raw : t
  val lines : t
  val dv : t
  val symref : t
  val pageno : t
  val query : t
  val symval : t
  val br : t
  val sp : t
  val sk : t
  val in_ : t
  val ir : t
  val il : t
  val un : t
  val of_ : t
  val ll : t
  val fo : t
  val nf : t
  val ju : t
  val pa : t
  val cp : t
  val cc : t
  val cb : t
  val bx : t
  val hr : t
  val vr : t
  val kp : t
  val fn : t
  val rh_element : t
  val rf_element : t
  val rh : t
  val rf : t
  val h : t
  val dh : t
  val tc : t
  val tcmark : t
  val tcentry : t
  val sx : t
  val tp : t
  val tb : t
  val bf : t
  val pf : t
  val df : t
  val hy : t
  val hw : t
  val rc : t
  val bc : t
  val fl : t
  val ls : t
  val sb : t
  val ws : t
  val es : t
  val wz : t
  val is : t
  val ic : t
  val ud : t
  val dr : t
  val pn : t
  val pl : t
  val pw : t
  val pm : t
  val tm : t
  val bm : t
  val cl : t
  val cd : t
  val sc : t
  val mc : t
  val sa : t
  val re : t
  val fv : t
  val pi : t
  val ix : t
end

type declared = { node : t; brk : brk; from : string }

val declared : declared list
