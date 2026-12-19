(* Canonical XML serializer. *)

let ns_uri = "urn:x-gml:canonical"
let raw_name = Node.qname Node.N.raw

(* Escape for both character data and (double-quoted) attribute values.
   What XML 1.0 cannot represent (Char production, section 2.2) becomes
   U+FFFD: the control characters other than tab, newline and carriage
   return, a byte that is not part of valid UTF-8 (a surrogate included),
   and the noncharacters U+FFFE and U+FFFF. *)
let replacement = "\xEF\xBF\xBD"

let escape ~attr b s =
  let n = String.length s in
  let rec go i =
    if i < n then
      match s.[i] with
      | '&' -> add i "&amp;"
      | '<' -> add i "&lt;"
      | '>' -> add i "&gt;"
      | '"' -> add i "&quot;"
      | '\n' when attr -> add i "&#10;"
      | '\t' when attr -> add i "&#9;"
      | '\r' -> add i "&#13;"
      | ('\n' | '\t') as c ->
          Buffer.add_char b c;
          go (i + 1)
      | c when Char.code c < 0x20 -> add i replacement
      | c when Char.code c < 0x80 ->
          Buffer.add_char b c;
          go (i + 1)
      | _ ->
          let d = String.get_utf_8_uchar s i in
          let l = Uchar.utf_decode_length d in
          let u = Uchar.to_int (Uchar.utf_decode_uchar d) in
          if Uchar.utf_decode_is_valid d && u <> 0xFFFE && u <> 0xFFFF then
            Buffer.add_substring b s i l
          else Buffer.add_string b replacement;
          go (i + l)
  and add i r =
    Buffer.add_string b r;
    go (i + 1)
  in
  go 0

(* A comment may not hold "--" or end in "-" (XML 1.0, section 2.5):
   a blank goes between two hyphens. *)
let comment_text c =
  let b = Buffer.create (String.length c) in
  String.iteri
    (fun i ch ->
      Buffer.add_char b ch;
      if ch = '-' && (i + 1 = String.length c || c.[i + 1] = '-') then
        Buffer.add_char b ' ')
    c;
  Buffer.contents b

let add_attrs b attrs =
  List.iter
    (fun (k, v) ->
      Buffer.add_char b ' ';
      Buffer.add_string b k;
      Buffer.add_string b "=\"";
      escape ~attr:true b v;
      Buffer.add_char b '"')
    attrs

let rec add_node b = function
  | Tree.Text s -> escape ~attr:false b s
  | Tree.Hint (name, attrs) ->
      Buffer.add_string b "<gml:";
      Buffer.add_string b name;
      add_attrs b attrs;
      Buffer.add_string b "/>"
  | Tree.Raw (backend, content) ->
      Buffer.add_char b '<';
      Buffer.add_string b raw_name;
      add_attrs b [ ("backend", backend) ];
      Buffer.add_char b '>';
      escape ~attr:false b content;
      Buffer.add_string b "</";
      Buffer.add_string b raw_name;
      Buffer.add_char b '>'
  | Tree.Element (name, attrs, children) -> add_element b name attrs children

and add_element b name attrs children =
  Buffer.add_char b '<';
  Buffer.add_string b name;
  add_attrs b attrs;
  if children = [] then Buffer.add_string b "/>"
  else begin
    Buffer.add_char b '>';
    List.iter (add_node b) children;
    Buffer.add_string b "</";
    Buffer.add_string b name;
    Buffer.add_char b '>'
  end

(** Serialize a whole document. The root element gets the [gml] namespace
    declaration (unless it already carries one). *)
let document root =
  let b = Buffer.create 4096 in
  Buffer.add_string b "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n";
  (match root with
  | Tree.Element (name, attrs, children) ->
      let attrs =
        if List.mem_assoc "xmlns:gml" attrs then attrs
        else ("xmlns:gml", ns_uri) :: attrs
      in
      add_element b name attrs children
  | n -> add_node b n);
  Buffer.add_char b '\n';
  Buffer.contents b

(** Serialize a data file kept in the source tree, so that it diffs well: one
    element per line, indented by its depth (an element holding text is one
    line), after the XML declaration and the comment [comment]; no namespace is
    added (the root declares its own). *)
let data_file ?comment root =
  let b = Buffer.create 4096 in
  Buffer.add_string b "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n";
  Option.iter
    (fun c -> Printf.bprintf b "<!-- %s -->\n" (comment_text c))
    comment;
  let rec line depth node =
    Buffer.add_string b (String.make depth ' ');
    (match node with
    | Tree.Element (name, attrs, (_ :: _ as children))
      when List.for_all
             (function Tree.Element _ -> true | _ -> false)
             children ->
        Buffer.add_char b '<';
        Buffer.add_string b name;
        add_attrs b attrs;
        Buffer.add_string b ">\n";
        List.iter (line (depth + 1)) children;
        Buffer.add_string b (String.make depth ' ');
        Buffer.add_string b "</";
        Buffer.add_string b name;
        Buffer.add_char b '>'
    | n -> add_node b n);
    Buffer.add_char b '\n'
  in
  line 0 root;
  Buffer.contents b
