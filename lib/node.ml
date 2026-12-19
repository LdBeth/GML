(* The nodes the engine writes in the canonical tree ([Be_xml]: the
   namespace urn:x-gml:canonical, serialized gml:NAME), and the formatting
   state properties that state hints set.

   Every canonical node and state property is declared once here, purely as
   data ([P] and [N], plus [declared] for the nodes no control-word row of
   [Hints.table] puts out).  The description that the stylesheets and
   gml.tex share (xslt/gml-shared.xml and share/tex/gml-shared.tex, made by
   gmlshare from lib/shared.ml) is built directly from these values, with no
   module-init registration side effects. *)

(* Whether a control word breaks (LR Table 13, p.441; [Hints]); for a
   hint, the values of its break= attribute.  [Varies]: it depends on the
   operands or on the word that puts the hint out. *)
type brk = Yes | No | Varies | Not_a_hint
type tier = Block | Inline

type property = { prop : string; tier : tier; initial : string }
(** A property of the formatting state that a backend scopes (xslt/scope.xsl):
    its name, its tier (a block scope contains inline ones, never the reverse)
    and its value before any hint sets it. *)

(* An event acts where it stands; a state hint sets the properties
   [sets] until changed.  [conditional]: only some hints of the name are
   state (an .in/.ir for a distance, temporary="yes", is not; a .hy is
   only with mode=): the condition is the backend's. *)
type cls = Event | State of { sets : property list; conditional : bool }

type kind =
  | Root  (** the document element *)
  | Element  (** an element holding text of another flow, or a heading *)
  | Scope  (** the text of counted input lines ([Doc.scope]) *)
  | Hint of cls  (** an empty formatting hint *)
  | Raw  (** backend passthrough *)

type t = { name : string; kind : kind }

let qname n = "gml:" ^ n.name
let event name = { name; kind = Hint Event }

let state ?(conditional = false) name sets =
  { name; kind = Hint (State { sets; conditional }) }

let element name = { name; kind = Element }

(* The formatting state properties that state hints set, in xslt/scope.xsl's
   order (the attribute order of its gml:scope): block properties first, then
   inline ones. *)
module P = struct
  let block prop initial = { prop; tier = Block; initial }
  let inline prop initial = { prop; tier = Inline; initial }
  let initial_fill = true
  let initial_hyph = false
  let in_ = block "in" "0"
  let ir = block "ir" "0"
  let of_ = block "of" "0"
  let ll = block "ll" "default"
  let fill = block "fill" (if initial_fill then "yes" else "no")
  let align = block "align" "justify"
  let overdraw = block "overdraw" "extend"
  let tp = block "tp" "default"
  let tb = block "tb" "default"
  let ls = block "ls" "default"
  let wz = block "wz" "default"
  let bc = block "bc" "default"
  let font = inline "font" "initial"
  let hy = inline "hy" (if initial_hyph then "on" else "off")
  let ws = inline "ws" "default"
  let es = inline "es" "default"
  let sb = inline "sb" "default"
  let ud = inline "ud" "default"

  (* the revision code marking the text: the character of the active
     code, "" when none is active or its character is a blank (a blank
     marks nothing) *)
  let rc = inline "rc" ""

  let all =
    [
      in_;
      ir;
      of_;
      ll;
      fill;
      align;
      overdraw;
      tp;
      tb;
      ls;
      wz;
      bc;
      font;
      hy;
      ws;
      es;
      sb;
      ud;
      rc;
    ]
end

(* Every canonical gml:* node the engine writes. *)
module N = struct
  let doc = { name = "doc"; kind = Root }
  let raw = { name = "raw"; kind = Raw }
  let lines = { name = "lines"; kind = Scope }
  let dv = event "dv"
  let symref = element "symref"
  let pageno = event "pageno"
  let query = event "query"
  let symval = event "symval"
  let br = event "br"
  let sp = event "sp"
  let sk = event "sk"
  let in_ = state ~conditional:true "in" [ P.in_; P.of_ ]
  let ir = state ~conditional:true "ir" [ P.ir ]
  let il = event "il"
  let un = event "un"
  let of_ = state "of" [ P.of_ ]
  let ll = state "ll" [ P.ll ]
  let mode = [ P.fill; P.align; P.overdraw ]
  let fo = state "fo" mode
  let nf = state "nf" mode
  let ju = state "ju" mode
  let pa = event "pa"
  let cp = event "cp"
  let cc = event "cc"
  let cb = event "cb"
  let bx = event "bx"
  let hr = event "hr"
  let vr = event "vr"
  let kp = event "kp"
  let fn = element "fn"
  let rh_element = element "rh"
  let rf_element = element "rf"
  let rh = event "rh"
  let rf = event "rf"
  let h = element "h"
  let dh = event "dh"
  let tc = event "tc"
  let tcmark = event "tcmark"
  let tcentry = event "tcentry"
  let sx = event "sx"
  let tp = state "tp" [ P.tp ]
  let tb = state "tb" [ P.tb ]
  let bf = state "bf" [ P.font ]
  let pf = state "pf" [ P.font ]
  let df = event "df"
  let hy = state ~conditional:true "hy" [ P.hy ]
  let hw = event "hw"
  let rc = state ~conditional:true "rc" [ P.rc ]
  let bc = state "bc" [ P.bc ]
  let fl = event "fl"
  let ls = state "ls" [ P.ls ]
  let sb = state "sb" [ P.sb ]
  let ws = state "ws" [ P.ws ]
  let es = state "es" [ P.es ]
  let wz = state "wz" [ P.wz ]
  let is = event "is"
  let ic = event "ic"
  let ud = state "ud" [ P.ud ]
  let dr = event "dr"
  let pn = event "pn"
  let pl = event "pl"
  let pw = event "pw"
  let pm = event "pm"
  let tm = event "tm"
  let bm = event "bm"
  let cl = event "cl"
  let cd = event "cd"
  let sc = event "sc"
  let mc = event "mc"
  let sa = event "sa"
  let re = event "re"
  let fv = event "fv"
  let pi = event "pi"
  let ix = event "ix"
end

(* The nodes no row of the [Hints] table puts out: [brk] the break a
   hint carries, [from] what puts it out. *)
type declared = { node : t; brk : brk; from : string }

let declared =
  [
    { node = N.doc; brk = Not_a_hint; from = "the document" };
    { node = N.raw; brk = Not_a_hint; from = ".xr" };
    {
      node = N.symref;
      brk = Not_a_hint;
      from = "a global symbol in a running heading or footing";
    };
    {
      node = N.pageno;
      brk = No;
      from = "the page number symbol in a running heading or footing";
    };
    { node = N.query; brk = No; from = "&$PN or &$LC under gml -aux" };
    {
      node = N.symval;
      brk = No;
      from = "a change of a symbol referred to in a running heading or footing";
    };
  ]
