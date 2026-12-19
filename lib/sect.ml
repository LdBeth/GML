(* Headings (.h0-.h6, .dh), table of contents (.pt, .tc), split text (.sx)
   and index (.pi, .ix) control words. *)

open Ctx
module N = Node.N

let doc ctx = ctx.Ctx.doc
let lc = String.lowercase_ascii
let yn b = if b then "yes" else "no"
let emit = Ctx.emit_hint

(* ---- headings, toc, split text ---------------------------------------------- *)

(* .h0-.h6; a level defined NUM ([.dh n num], SH20-9161-3 p.247) is
   numbered with the head-level counter ([Headctr]): num="1.0", "1.2".
   A level with a table of contents entry (TC, SH35-0069 Figure 14:
   levels 0-3) records it ([Toc]: the text as put out, with its number)
   and marks the heading with the hint gml:tcmark anchor=ID, whose page
   is the entry's; a TO level (level 0 initially) puts out only the mark,
   no heading (SH20-9161-3 .DH TO). *)
let heading n ctx ops =
  let d = doc ctx in
  let num =
    if n > 0 && Hashtbl.mem ctx.dh_num n then begin
      Headctr.step ctx.hctr n;
      [ ("num", Headctr.number ctx.hctr n) ]
    end
    else []
  in
  let def = Toc.def ctx.toc n in
  let line = Scan.lstrip_spaces ops in
  let text = Scan.rstrip_spaces line in
  let entry =
    if def.Toc.tc && not (Doc.muted d) then
      let prefix = match num with [ (_, v) ] -> v ^ " " | _ -> "" in
      Some (Toc.add ctx.toc (Toc.Head n) (prefix ^ Doc.output_text d text))
    else None
  in
  let mark () =
    Option.iter
      (fun e -> emit ctx "tcmark" ~brk:false [ ("anchor", e.Toc.id) ])
      entry
  in
  if def.Toc.only then mark ()
  else begin
    Doc.start_element ~eol:true d (Node.qname N.h)
      ((("level", string_of_int n) :: num) @ [ ("break", "yes") ]);
    mark ();
    if line = "" then ignore (Doc.end_element d (Node.qname N.h))
    else Ctx.push_text ctx line
  end

(* .dh n options (LR p.136-138): kept as a hint (the backends read the
   layout options from it); NUM / NONUM (the last one given) are also
   recorded for the numbering of .hn, and the table of contents options
   (TC NTC TO NTO TS NTS DOT NODOT TCIN h TFONT f) for its entries
   ([Toc]); .dh n alone restores the level's initial definition. *)
let dh_flags =
  [
    "br";
    "nbr";
    "pa";
    "npa";
    "tc";
    "ntc";
    "to";
    "nto";
    "ts";
    "nts";
    "up";
    "nup";
    "us";
    "nus";
    "dot";
    "nodot";
    "num";
    "nonum";
    "sect";
    "nosect";
    "autohy";
    "nohy";
    "center";
    "left";
    "inside";
    "outside";
    "right";
    "oj";
    "noj";
    "nohang";
  ]

let dh_valued = [ "font"; "tfont"; "skbf"; "spaf"; "spbf"; "tcin"; "hang" ]

let define_head ctx ops =
  match Scan.first_word ops with
  | "", _ -> Ctx.error ctx ".dh: head level expected"
  | n, rest -> (
      match int_of_string_opt n with
      | Some l when l >= 0 && l <= 6 ->
          (let ws = Units.tokens rest in
           if ws = [] then begin
             Hashtbl.remove ctx.dh_num l;
             Toc.reset ctx.toc l
           end;
           let rec go = function
             | [] -> ()
             | w :: rest -> (
                 match lc w with
                 | "num" ->
                     Hashtbl.replace ctx.dh_num l ();
                     go rest
                 | "nonum" ->
                     Hashtbl.remove ctx.dh_num l;
                     go rest
                 | k when List.mem k dh_flags ->
                     ignore (Toc.option ctx.toc l w ~value:None);
                     go rest
                 | k when List.mem k dh_valued -> (
                     let value =
                       match rest with v :: _ -> Some v | [] -> None
                     in
                     let value =
                       if k = "tcin" then
                         Option.map (Units.norm Units.Horizontal) value
                       else value
                     in
                     match k with
                     | "tcin" | "tfont" -> (
                         match Toc.option ctx.toc l w ~value with
                         | `Took -> go (List.tl rest)
                         | `Missing ->
                             Ctx.error ctx ".dh %d: %s: a value expected" l w
                         | `Done | `Other -> go rest)
                     | "font" when value = None -> ()
                     | _ when value = None ->
                         Ctx.error ctx ".dh %d: %s: a value expected" l w
                     | _ -> go (List.tl rest))
                 | _ ->
                     Ctx.warn ctx ".dh %d: unknown option %s (ignored)" l w;
                     go rest)
           in
           go ws);
          emit ctx "dh" ~brk:false [ ("level", n); ("spec", rest) ]
      | Some l -> Ctx.error ctx ".dh: head level 0 to 6 expected, not %d" l
      | None -> Ctx.error ctx ".dh: head level 0 to 6 expected, not %s" n)

(* .pt text | .pt .xx ... (SH35-0069 p.155-156): a line of the table of
   contents with the current page (DSMUTTOC gets ".'sx F /text/./page/"),
   or a control word line put into it as it is; leading blanks of a text
   line go.  The page is that of the hint gml:tcmark put out here. *)
let put_toc ctx ops =
  if ops <> "" && ops.[0] = '.' then
    ignore (Toc.add ctx.toc (Toc.Control ops) "")
  else
    let text = Scan.trim_spaces ops in
    if text <> "" && not (Doc.muted (doc ctx)) then begin
      let e = Toc.add ctx.toc Toc.Line (Doc.output_text (doc ctx) text) in
      emit ctx "tcmark" ~brk:false [ ("anchor", e.Toc.id) ]
    end

(* .tc [n] [title | /] (SH35-0069 p.156-157) *)
let toc ctx ops =
  let d = doc ctx in
  let n, rest = Scan.first_word ops in
  let reserve, title =
    match int_of_string_opt n with
    | Some _ -> ([ ("reserve", n) ], rest)
    | None -> ([], Scan.trim_spaces ops)
  in
  let title =
    if title = "/" then None
    else if title <> "" then Some title
    else
      match Ctx.Sym.get ctx "SYSCONTENT" with
      | Some v when v <> "" -> Some v
      | _ -> Some "CONTENTS"
  in
  emit ctx "tc" ~brk:true (("action", "begin") :: reserve);
  if not (Doc.muted d) then begin
    Option.iter
      (fun t ->
        Doc.start_element ~eol:true d (Node.qname N.h)
          [ ("level", "1"); ("break", "yes") ];
        Doc.text d t)
      title;
    List.iter
      (fun (e : Toc.entry) ->
        match e.kind with
        | Toc.Control line -> ctx.Ctx.process ctx (Ctx.Split true) line
        | Toc.Head _ | Toc.Line ->
            if e.skip then
              emit ctx "sk" ~brk:true [ ("n", "1"); ("unit", "line") ];
            let page =
              match e.page with
              | Some p -> Some p
              | None -> ctx.Ctx.pass.page_of e.id
            in
            emit ctx "tcentry" ~brk:true
              ([
                 ( "level",
                   match e.kind with Toc.Head l -> string_of_int l | _ -> "pt"
                 );
                 ("text", e.text);
               ]
              @ (if e.indent = "0" then []
                 else [ ("indent", Units.norm Units.Horizontal e.indent) ])
              @ (match e.font with Some f -> [ ("font", f) ] | None -> [])
              @ [ ("dot", yn e.dot) ]
              @
              match page with
              | Some p -> [ ("page", p) ]
              | None -> [ ("anchor", e.id) ]))
      (Toc.printable ctx.toc)
  end;
  emit ctx "tc" ~brk:true (("action", "end") :: reserve)

(* [p] without the deferred references written in it by [Doc.field_text]
   (U+E001 NAME U+E002 value U+E003) *)
let outside_symrefs p =
  let o = "\u{E001}" and c = "\u{E003}" in
  let find sub i =
    let n = String.length p and k = String.length sub in
    let rec go i =
      if i + k > n then None
      else if String.sub p i k = sub then Some i
      else go (i + 1)
    in
    go i
  in
  let b = Buffer.create (String.length p) in
  let rec go i =
    match find o i with
    | None -> Buffer.add_string b (String.sub p i (String.length p - i))
    | Some j -> (
        Buffer.add_string b (String.sub p i (j - i));
        match find c j with Some e -> go (e + String.length c) | None -> ())
  in
  go 0;
  Buffer.contents b

(* .sx [f] [c] /left/fill/right/ (p.76) *)
let split_text ctx ops =
  let rec opts acc s =
    let w, rest = Scan.first_word s in
    match lc w with
    | "f" -> opts (("fold", "yes") :: acc) rest
    | "c" -> opts (("center", "yes") :: acc) rest
    | _ -> (List.rev acc, Scan.trim_spaces s)
  in
  let fl, s = opts [] ops in
  if s = "" then Ctx.error ctx ".sx: delimited text expected"
  else
    let d = s.[0] in
    match Line.split_on d (String.sub s 1 (String.length s - 1)) with
    | l :: f :: r :: _ ->
        let ps = ctx.chars.Chars.ps in
        let out = Doc.field_text (doc ctx) in
        if
          Doc.in_running (doc ctx)
          && List.exists (fun f -> Line.index_sep f 0 ps <> None) [ l; f; r ]
        then begin
          let pieces =
            List.map (fun f -> List.map out (Line.split_on ps f)) [ l; f; r ]
          in
          let m =
            if
              List.exists
                (List.exists (fun p -> String.contains (outside_symrefs p) ps))
                pieces
            then "\u{E000}"
            else String.make 1 ps
          in
          emit ctx "sx" ~brk:true
            (List.combine
               [ "left"; "fill"; "right" ]
               (List.map (String.concat m) pieces)
            @ fl
            @ [ ("pagesym", m) ])
        end
        else
          emit ctx "sx" ~brk:true
            ([ ("left", out l); ("fill", out f); ("right", out r) ] @ fl)
    | _ -> Ctx.error ctx ".sx: three delimited fields expected"

(* ---- index ---------------------------------------------------------------------- *)

(* The fields of a delimited string: the first nonblank character is the
   delimiter; a delimiter at the end closes the last field, one in a text
   variable is text ([Line.index_sep]).  Returns the fields and the rest
   after [max] fields. *)
let delimited ?(max = max_int) s =
  let s = Scan.trim_spaces s in
  if s = "" then ([], "")
  else
    let d = s.[0] in
    let rec go i n acc =
      if n = max then (List.rev acc, String.sub s i (String.length s - i))
      else
        match Line.index_sep s i d with
        | Some j -> go (j + 1) (n + 1) (String.sub s i (j - i) :: acc)
        | None ->
            let last = String.sub s i (String.length s - i) in
            (List.rev (if last = "" then acc else last :: acc), "")
    in
    go 1 0 []

(* .pi [start|end|order|ref] [key /k1/k2/k3/] /t1[/t2[/t3[/page]]]
   (SH20-9161-3 p.297, SH35-0069 p.213-218) *)
let put_index ctx ops =
  let rec opts acc s =
    let w, rest = Scan.first_word s in
    match lc w with
    | ("start" | "end" | "order" | "ref") as o -> opts ((o, "yes") :: acc) rest
    | "key" ->
        let keys, rest = delimited ~max:3 rest in
        let keys =
          List.mapi (fun i k -> (Printf.sprintf "k%d" (i + 1), k)) keys
        in
        opts
          (List.rev_append (List.filter (fun (_, k) -> k <> "") keys) acc)
          rest
    | _ -> (List.rev acc, s)
  in
  if Ctx.Sym.get ctx "$INDX" = Some "1" then
    let o, rest = opts [] ops in
    let fields, _ = delimited rest in
    let terms, page =
      match fields with
      | t1 :: t2 :: t3 :: p :: _ -> ([ t1; t2; t3 ], Some p)
      | l -> (l, None)
    in
    let rec trim = function "" :: l -> trim l | l -> l in
    let terms = List.rev (trim (List.rev terms)) in
    let ps = String.make 1 ctx.chars.Chars.ps in
    let page =
      match page with
      | None -> []
      | Some p when Scan.trim_spaces p = ps -> []
      | Some "" -> [ ("pageref", "no") ]
      | Some p -> [ ("page", p) ]
    in
    let terms, see =
      if List.mem_assoc "ref" o then (
        match List.rev terms with
        | r :: (_ :: _ as l) -> (List.rev l, [ ("see", r) ])
        | _ ->
            Ctx.error ctx ".pi ref: at least two terms expected";
            (terms, []))
      else (terms, [])
    in
    if terms = [] then Ctx.error ctx ".pi: index term expected"
    else
      emit ctx "pi" ~brk:false
        (List.mapi (fun i t -> (Printf.sprintf "t%d" (i + 1), t)) terms
        @ List.filter (fun (k, _) -> k.[0] = 'k') o
        @ List.filter (fun (k, _) -> k <> "ref" && k.[0] <> 'k') o
        @ see @ page)

(* .ix [n] [name | control | /] (SH20-9161-3 p.291, SH35-0069 p.213) *)
let index ctx ops =
  let n, rest = Scan.first_word ops in
  let reserve, rest =
    match int_of_string_opt n with
    | Some _ -> ([ ("reserve", n) ], rest)
    | None -> ([], Scan.trim_spaces ops)
  in
  let title =
    if rest = "" then []
    else if rest = "/" then [ ("title", "") ]
    else if rest.[0] = ctx.chars.Chars.cw_ind then begin
      ctx.process ctx (Ctx.Split ctx.subst.line_substituted) rest;
      [ ("title", "") ]
    end
    else [ ("title", rest) ]
  in
  emit ctx "ix" ~brk:true (reserve @ title)
