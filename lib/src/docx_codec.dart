import 'dart:convert';

import 'document.dart';
import 'document_block.dart';
import 'document_builder.dart';
import 'document_codec.dart';
import 'docx_xml.dart';
import 'docx_zip.dart';
import 'geometry.dart';
import 'text_embed.dart';
import 'text_style.dart';

/// The format of Word: the file of a document of Word.
///
/// The file of a document of Word is a package: a ZIP archive with the parts
/// of the document inside it. The reader understands the paragraphs, the
/// headings, the lists, the quotes, the pieces of code, the bold, the
/// slanted, the underlined, the struck through, the color of the text, the
/// links and the pictures. The writer writes them back.
///
/// The codec needs `dart:io` for the squeeze of the archive, because the
/// squeeze of the archives is a part of the library of the system.
final class DocxCodec extends DocumentCodec {
  @override
  String get format => 'docx';

  @override
  bool canRead(List<int> bytes) {
    if (bytes.length < 4 || bytes[0] != 0x50 || bytes[1] != 0x4B) return false;
    try {
      return ZipReader(bytes).file('word/document.xml') != null;
    } on FormatException {
      return false;
    }
  }

  @override
  Document read(List<int> bytes) {
    final archive = ZipReader(bytes);
    final part = archive.file('word/document.xml');
    if (part == null) {
      throw const FormatException('The file has no document of Word.');
    }
    final tree = parseXml(utf8.decode(part.data));
    final body = tree.child('body');
    if (body == null) {
      throw const FormatException('The document of Word has no body.');
    }
    final relations = _relations(archive);
    final numbering = _numbering(archive);
    final builder = DocumentBuilder();
    for (final paragraph in body.childrenNamed('p')) {
      _readParagraph(builder, paragraph, relations, numbering, archive);
    }
    return builder.build();
  }

  @override
  List<int> write(Document document) {
    final relations = _RelationWriter();
    final body = _writeBody(document, relations);
    final writer = ZipWriter()
      ..add('[Content_Types].xml', utf8.encode(_contentTypes(relations)))
      ..add('_rels/.rels', utf8.encode(_rootRelations))
      ..add('word/_rels/document.xml.rels', utf8.encode(relations.toXml()))
      ..add('word/styles.xml', utf8.encode(_styles))
      ..add('word/numbering.xml', utf8.encode(_numberingXml))
      ..add('word/document.xml', utf8.encode(body));
    for (final media in relations.media) {
      writer.add('word/media/${media.name}', media.data);
    }
    return writer.build();
  }

  /// The relations of the parts of the package.
  static Map<String, _Relation> _relations(ZipReader archive) {
    final relations = <String, _Relation>{};
    final part = archive.file('word/_rels/document.xml.rels');
    if (part == null) return relations;
    final tree = parseXml(utf8.decode(part.data));
    for (final relation in tree.childrenNamed('Relationship')) {
      final id = relation.attribute('Id');
      final target = relation.attribute('Target');
      if (id == null || target == null) continue;
      relations[id] = _Relation(
        target: target,
        type: relation.attribute('Type') ?? '',
        external: relation.attribute('TargetMode') == 'External',
      );
    }
    return relations;
  }

  /// The kinds of the lists of the package.
  ///
  /// The kind of a list is the kind of the numbers of it: the list with the
  /// numbers that count is ordered, and the list with the dots is not.
  static Map<String, bool> _numbering(ZipReader archive) {
    final kinds = <String, bool>{};
    final part = archive.file('word/numbering.xml');
    if (part == null) return kinds;
    final tree = parseXml(utf8.decode(part.data));
    final formats = <String, String>{};
    for (final abstract in tree.childrenNamed('abstractNum')) {
      final id = abstract.attribute('abstractNumId');
      if (id == null) continue;
      for (final level in abstract.childrenNamed('lvl')) {
        if (formats.containsKey(id)) break;
        final format = level.child('numFmt');
        if (format == null) continue;
        final value = format.attribute('val');
        if (value != null) formats[id] = value;
      }
    }
    for (final number in tree.childrenNamed('num')) {
      final id = number.attribute('numId');
      final abstract = number.child('abstractNumId');
      if (id == null || abstract == null) continue;
      final value = abstract.attribute('val');
      if (value == null) continue;
      final format = formats[value];
      if (format == null) continue;
      kinds[id] =
          format == 'decimal' ||
          format == 'upperRoman' ||
          format == 'lowerRoman';
    }
    return kinds;
  }

  /// Reads one paragraph of the document of Word.
  static void _readParagraph(
    DocumentBuilder builder,
    XmlElement paragraph,
    Map<String, _Relation> relations,
    Map<String, bool> numbering,
    ZipReader archive,
  ) {
    final kind = _kindOfParagraph(paragraph, numbering);
    builder.openBlock(kind.type, attributes: kind.attributes);
    for (final child in paragraph.children) {
      switch (child.name) {
        case 'r':
          _readRun(builder, child, relations, archive);
        case 'hyperlink':
          _readHyperlink(builder, child, relations, archive);
        case 'bookmarkStart':
        case 'bookmarkEnd':
        case 'proofErr':
          break;
        default:
          break;
      }
    }
    builder.closeBlock();
  }

  /// The kind of the block that the paragraph of Word is.
  static _BlockKind _kindOfParagraph(
    XmlElement paragraph,
    Map<String, bool> numbering,
  ) {
    final properties = paragraph.child('pPr');
    final style = properties?.child('pStyle')?.attribute('val') ?? '';
    final number = properties?.child('numPr');
    if (number != null) {
      final id = number.child('numId')?.attribute('val');
      final ordered = id == null ? false : (numbering[id] ?? false);
      return _BlockKind(BlockTypes.listItem, <String, Object?>{
        'ordered': ordered,
      });
    }
    if (style.toLowerCase().contains('quote')) {
      return const _BlockKind(BlockTypes.quote, null);
    }
    if (style.toLowerCase().contains('code')) {
      return const _BlockKind(BlockTypes.code, null);
    }
    final lower = style.toLowerCase();
    if (lower.startsWith('heading')) {
      final digits = _digitsOf(lower.replaceFirst('heading', ''));
      final level = digits.isEmpty ? 1 : int.parse(digits);
      return _BlockKind(BlockTypes.heading, <String, Object?>{
        'level': level.clamp(1, 6),
      });
    }
    return const _BlockKind(BlockTypes.paragraph, null);
  }

  /// The digits of the text.
  static String _digitsOf(String text) {
    final buffer = StringBuffer();
    for (final rune in text.runes) {
      if (rune >= 0x30 && rune <= 0x39) buffer.writeCharCode(rune);
    }
    return buffer.toString();
  }

  /// Reads one run of the text of Word.
  static void _readRun(
    DocumentBuilder builder,
    XmlElement run,
    Map<String, _Relation> relations,
    ZipReader archive,
  ) {
    final style = _styleOfRun(run);
    for (final child in run.children) {
      switch (child.name) {
        case 't':
          builder.writeStyled(child.innerText, style);
        case 'br':
          builder.write('\n');
        case 'tab':
          builder.write('\t');
        case 'drawing':
          _readDrawing(builder, child, relations, archive);
        case 'pict':
        case 'rPr':
        case 'lastRenderedPageBreak':
          break;
        default:
          break;
      }
    }
  }

  /// Reads the text of a link.
  static void _readHyperlink(
    DocumentBuilder builder,
    XmlElement hyperlink,
    Map<String, _Relation> relations,
    ZipReader archive,
  ) {
    final id = hyperlink.attribute('id');
    final relation = id == null ? null : relations[id];
    final href = relation?.external == true ? relation?.target : null;
    if (href == null || href.isEmpty) {
      for (final child in hyperlink.children) {
        if (child.name == 'r') _readRun(builder, child, relations, archive);
      }
      return;
    }
    builder.pushTag('link', TextStyle(href: href));
    for (final child in hyperlink.children) {
      if (child.name == 'r') _readRun(builder, child, relations, archive);
    }
    builder.popTag();
  }

  /// Reads the picture of the text of Word.
  static void _readDrawing(
    DocumentBuilder builder,
    XmlElement drawing,
    Map<String, _Relation> relations,
    ZipReader archive,
  ) {
    final blip = _findBlip(drawing);
    final id = blip?.attribute('embed');
    final relation = id == null ? null : relations[id];
    final attributes = <String, Object?>{};
    if (relation != null) {
      final name = relation.target.split('/').last;
      attributes['name'] = name;
      final data = _mediaOf(relation.target, archive);
      if (data != null) attributes['data'] = base64Encode(data);
    }
    final extent = _findExtent(drawing);
    if (extent != null) {
      final width = _points(extent.attribute('cx'));
      final height = _points(extent.attribute('cy'));
      if (width != null) attributes['width'] = width;
      if (height != null) attributes['height'] = height;
    }
    builder.insertEmbed(type: 'image', attributes: attributes);
  }

  /// The bytes of the media of the package.
  static List<int>? _mediaOf(String target, ZipReader archive) {
    if (target.startsWith('http')) return null;
    final name = target.startsWith('/') ? target.substring(1) : 'word/$target';
    return archive.file(name)?.data;
  }

  /// The image of the drawing.
  static XmlElement? _findBlip(XmlElement element) {
    for (final child in element.children) {
      if (child.name == 'blip') return child;
      final found = _findBlip(child);
      if (found != null) return found;
    }
    return null;
  }

  /// The size of the drawing.
  static XmlElement? _findExtent(XmlElement element) {
    for (final child in element.children) {
      if (child.name == 'extent') return child;
      final found = _findExtent(child);
      if (found != null) return found;
    }
    return null;
  }

  /// The size of the drawing in the points of the page.
  static double? _points(String? value) {
    if (value == null) return null;
    final number = double.tryParse(value);
    if (number == null) return null;
    return number / 12700.0;
  }

  /// The look of the run of Word.
  static TextStyle _styleOfRun(XmlElement run) {
    final properties = run.child('rPr');
    if (properties == null) return TextStyle();
    var style = TextStyle();
    if (_isOn(properties.child('b'))) {
      style = style.merge(TextStyle(bold: true));
    }
    if (_isOn(properties.child('i'))) {
      style = style.merge(TextStyle(italic: true));
    }
    if (_isOn(properties.child('strike'))) {
      style = style.merge(TextStyle(strikethrough: true));
    }
    final underline = properties.child('u');
    if (underline != null && _isOn(underline)) {
      style = style.merge(TextStyle(underline: true));
    }
    final color = properties.child('color')?.attribute('val');
    if (color != null && color.length == 6) {
      style = style.merge(
        TextStyle(color: Color(0xFF000000 | int.parse(color, radix: 16))),
      );
    }
    return style;
  }

  /// Whether the mark of Word is on.
  static bool _isOn(XmlElement? mark) {
    if (mark == null) return false;
    final value = mark.attribute('val');
    if (value == null) return true;
    return value != '0' && value != 'false' && value != 'none';
  }

  /// Writes the body of the document of Word.
  static String _writeBody(Document document, _RelationWriter relations) {
    final writer = XmlWriter();
    writer.open('w:document', const <String, String>{
      'xmlns:w': 'http://schemas.openxmlformats.org/wordprocessingml/2006/main',
      'xmlns:r':
          'http://schemas.openxmlformats.org/officeDocument/2006/relationships',
      'xmlns:wp':
          'http://schemas.openxmlformats.org/drawingml/2006/wordprocessingDrawing',
      'xmlns:a': 'http://schemas.openxmlformats.org/drawingml/2006/main',
      'xmlns:pic': 'http://schemas.openxmlformats.org/drawingml/2006/picture',
    });
    writer.open('w:body');
    for (final block in document.blocks) {
      _writeParagraph(writer, document, block, relations);
    }
    writer.empty('w:sectPr');
    writer.close('w:body');
    writer.close('w:document');
    return '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n'
        '${writer.toXml()}';
  }

  /// Writes one paragraph of the document of Word.
  static void _writeParagraph(
    XmlWriter writer,
    Document document,
    DocumentBlock block,
    _RelationWriter relations,
  ) {
    writer.open('w:p');
    final properties = _propertiesOfBlock(block);
    if (properties != null) {
      writer.open('w:pPr');
      properties(writer, relations);
      writer.close('w:pPr');
    }
    for (final run in _runsOfBlock(document, block)) {
      _writeRun(writer, document, run, relations);
    }
    writer.close('w:p');
  }

  /// The properties of the block of Word.
  static void Function(XmlWriter, _RelationWriter)? _propertiesOfBlock(
    DocumentBlock block,
  ) {
    switch (block.type) {
      case BlockTypes.heading:
        final level = block.attributes['level'];
        final depth = level is int ? level.clamp(1, 6) : 1;
        return (writer, relations) => writer.empty('w:pStyle', <String, String>{
          'w:val': 'Heading$depth',
        });
      case BlockTypes.quote:
        return (writer, relations) =>
            writer.empty('w:pStyle', <String, String>{'w:val': 'Quote'});
      case BlockTypes.code:
        return (writer, relations) =>
            writer.empty('w:pStyle', <String, String>{'w:val': 'Code'});
      case BlockTypes.listItem:
        final ordered = block.attributes['ordered'] == true;
        return (writer, relations) {
          writer.open('w:numPr');
          writer.empty('w:ilvl', const <String, String>{'w:val': '0'});
          writer.empty('w:numId', <String, String>{
            'w:val': ordered ? '2' : '1',
          });
          writer.close('w:numPr');
        };
      default:
        return null;
    }
  }

  /// The runs of the block.
  ///
  /// The runs are the pieces of the text of the block that have a look of
  /// their own, so the text of the block is written in the order it stands.
  static List<_Run> _runsOfBlock(Document document, DocumentBlock block) {
    final text = document.text;
    final start = block.start.clamp(0, text.length);
    final end = block.end.clamp(start, text.length);
    final borders = <int>{start, end};
    for (final range in document.ranges) {
      if (range.end <= start || range.start >= end) continue;
      borders
        ..add(range.start.clamp(start, end))
        ..add(range.end.clamp(start, end));
    }
    final points = borders.toList()..sort();
    final runs = <_Run>[];
    for (var index = 0; index + 1 < points.length; index++) {
      final from = points[index];
      final to = points[index + 1];
      if (to <= from) continue;
      final run = _Run(
        from,
        to,
        document.styleAt(from),
        _linkOf(document, from),
      );
      if (runs.isNotEmpty && runs.last.canJoin(run)) {
        runs.last.end = run.end;
        continue;
      }
      runs.add(run);
    }
    if (runs.isEmpty && end > start) {
      runs.add(_Run(start, end, document.styleAt(start), null));
    }
    return runs;
  }

  /// The link of the piece of the text.
  static String? _linkOf(Document document, int offset) {
    for (final range in document.ranges) {
      final name = range.tag;
      if (name == null || !range.covers(offset)) continue;
      final tag = document.tagTable.lookup(name);
      final href = tag?.style.href;
      if (href != null && href.isNotEmpty) return href;
    }
    return null;
  }

  /// Writes one run of the document of Word.
  static void _writeRun(
    XmlWriter writer,
    Document document,
    _Run run,
    _RelationWriter relations,
  ) {
    final text = document.text.substring(run.start, run.end);
    final embeds = _embedsIn(document, run);
    if (embeds.isEmpty) {
      final id = run.link == null ? null : relations.addLink(run.link!);
      if (id != null) writer.open('w:hyperlink', <String, String>{'r:id': id});
      _writeText(writer, text, run.style);
      if (id != null) writer.close('w:hyperlink');
      return;
    }
    var cursor = run.start;
    for (final embed in embeds) {
      if (embed.start > cursor) {
        _writeText(
          writer,
          text.substring(cursor - run.start, embed.start - run.start),
          run.style,
        );
      }
      _writeDrawing(writer, embed, relations);
      cursor = embed.end;
    }
    if (cursor < run.end) {
      _writeText(writer, text.substring(cursor - run.start), run.style);
    }
  }

  /// The objects that stand inside the piece of the text.
  static List<TextEmbed> _embedsIn(Document document, _Run run) {
    final embeds = <TextEmbed>[];
    for (final embed in document.embeds) {
      if (embed.end <= run.start || embed.start >= run.end) continue;
      embeds.add(embed);
    }
    return embeds;
  }

  /// Writes the text of a run.
  static void _writeText(XmlWriter writer, String text, TextStyle style) {
    if (text.isEmpty) return;
    writer.open('w:r');
    final properties = _propertiesOfStyle(style);
    if (properties != null) {
      writer.open('w:rPr');
      properties(writer);
      writer.close('w:rPr');
    }
    if (text.contains('\n')) {
      final parts = text.split('\n');
      for (var index = 0; index < parts.length; index++) {
        if (index > 0) writer.empty('w:br');
        if (parts[index].isEmpty) continue;
        writer.open('w:t', const <String, String>{'xml:space': 'preserve'});
        writer.text(parts[index]);
        writer.close('w:t');
      }
    } else {
      writer.open('w:t', const <String, String>{'xml:space': 'preserve'});
      writer.text(text);
      writer.close('w:t');
    }
    writer.close('w:r');
  }

  /// The properties of the look of the text.
  static void Function(XmlWriter)? _propertiesOfStyle(TextStyle style) {
    final parts = <void Function(XmlWriter)>[];
    if (style.bold == true) {
      parts.add((writer) => writer.empty('w:b'));
    }
    if (style.italic == true) {
      parts.add((writer) => writer.empty('w:i'));
    }
    if (style.underline == true) {
      parts.add(
        (writer) =>
            writer.empty('w:u', const <String, String>{'w:val': 'single'}),
      );
    }
    if (style.strikethrough == true) {
      parts.add((writer) => writer.empty('w:strike'));
    }
    final color = style.color;
    if (color != null) {
      final value = color.value.toRadixString(16).padLeft(8, '0').substring(2);
      parts.add(
        (writer) => writer.empty('w:color', <String, String>{
          'w:val': value.toUpperCase(),
        }),
      );
    }
    if (parts.isEmpty) return null;
    return (writer) {
      for (final part in parts) {
        part(writer);
      }
    };
  }

  /// Writes the picture of the object of the document.
  static void _writeDrawing(
    XmlWriter writer,
    TextEmbed embed,
    _RelationWriter relations,
  ) {
    final data = embed.attributes['data'];
    final bytes = data is String ? _decode(data) : null;
    if (bytes == null) return;
    final name = embed.attributes['name'];
    final file = name is String && name.isNotEmpty ? name : 'image.png';
    final id = relations.addMedia(file, bytes);
    final width = _emu(embed.attributes['width']);
    final height = _emu(embed.attributes['height']);
    writer.open('w:r');
    writer.open('w:drawing');
    writer.open('wp:inline', const <String, String>{
      'distT': '0',
      'distB': '0',
      'distL': '0',
      'distR': '0',
    });
    writer.empty('wp:extent', <String, String>{
      'cx': '$width',
      'cy': '$height',
    });
    writer.empty('wp:docPr', <String, String>{'id': '1', 'name': file});
    writer.open('a:graphic');
    writer.open('a:graphicData', const <String, String>{
      'uri': 'http://schemas.openxmlformats.org/drawingml/2006/picture',
    });
    writer.open('pic:pic');
    writer.open('pic:nvPicPr');
    writer.empty('pic:cNvPr', <String, String>{'id': '1', 'name': file});
    writer.empty('pic:cNvPicPr');
    writer.close('pic:nvPicPr');
    writer.open('pic:blipFill');
    writer.empty('a:blip', <String, String>{'r:embed': id});
    writer.open('a:stretch');
    writer.empty('a:fillRect');
    writer.close('a:stretch');
    writer.close('pic:blipFill');
    writer.open('pic:spPr');
    writer.open('a:xfrm');
    writer.empty('a:off', const <String, String>{'x': '0', 'y': '0'});
    writer.empty('a:ext', <String, String>{'cx': '$width', 'cy': '$height'});
    writer.close('a:xfrm');
    writer.open('a:prstGeom', const <String, String>{'prst': 'rect'});
    writer.empty('a:avLst');
    writer.close('a:prstGeom');
    writer.close('pic:spPr');
    writer.close('pic:pic');
    writer.close('a:graphicData');
    writer.close('a:graphic');
    writer.close('wp:inline');
    writer.close('w:drawing');
    writer.close('w:r');
  }

  /// The size of the picture in the units of the drawing.
  static int _emu(Object? value) {
    if (value is num) return (value * 12700).round();
    return 1905000;
  }

  /// The bytes of the data of the picture.
  static List<int>? _decode(String value) {
    try {
      return base64Decode(value);
    } on FormatException {
      return null;
    }
  }

  /// The kinds of the parts of the package.
  static String _contentTypes(_RelationWriter relations) {
    final buffer = StringBuffer()
      ..write('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n')
      ..write(
        '<Types xmlns="http://schemas.openxmlformats.org/package/2006/'
        'content-types">',
      )
      ..write(
        '<Default Extension="rels" ContentType="application/vnd.openxmlformats-'
        'package.relationships+xml"/>',
      )
      ..write('<Default Extension="xml" ContentType="application/xml"/>')
      ..write('<Default Extension="png" ContentType="image/png"/>')
      ..write('<Default Extension="jpeg" ContentType="image/jpeg"/>')
      ..write(
        '<Override PartName="/word/document.xml" ContentType="application/vnd.'
        'openxmlformats-officedocument.wordprocessingml.document.main+xml"/>',
      )
      ..write(
        '<Override PartName="/word/styles.xml" ContentType="application/vnd.'
        'openxmlformats-officedocument.wordprocessingml.styles+xml"/>',
      )
      ..write(
        '<Override PartName="/word/numbering.xml" ContentType="application/vnd.'
        'openxmlformats-officedocument.wordprocessingml.numbering+xml"/>',
      );
    for (final media in relations.media) {
      final extension = media.name.contains('.')
          ? media.name.split('.').last.toLowerCase()
          : 'png';
      buffer.write(
        '<Default Extension="$extension" ContentType="image/$extension"/>',
      );
    }
    buffer.write('</Types>');
    return buffer.toString();
  }

  /// The relations of the package itself.
  static const String _rootRelations =
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n'
      '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/'
      'relationships">'
      '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/'
      'officeDocument/2006/relationships/officeDocument" '
      'Target="word/document.xml"/>'
      '</Relationships>';

  /// The numbering of the lists of the package.
  ///
  /// The list with the dots has the number one, and the list that counts has
  /// the number two, so a reader of the file knows which list it is.
  static const String _numberingXml =
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n'
      '<w:numbering xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/'
      '2006/main">'
      '<w:abstractNum w:abstractNumId="0">'
      '<w:lvl w:ilvl="0"><w:numFmt w:val="bullet"/></w:lvl>'
      '</w:abstractNum>'
      '<w:abstractNum w:abstractNumId="1">'
      '<w:lvl w:ilvl="0"><w:numFmt w:val="decimal"/></w:lvl>'
      '</w:abstractNum>'
      '<w:num w:numId="1"><w:abstractNumId w:val="0"/></w:num>'
      '<w:num w:numId="2"><w:abstractNumId w:val="1"/></w:num>'
      '</w:numbering>';

  /// The styles of the document of Word.
  static const String _styles =
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n'
      '<w:styles xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/'
      '2006/main">'
      '<w:style w:type="paragraph" w:default="1" w:styleId="Normal">'
      '<w:name w:val="Normal"/></w:style>'
      '<w:style w:type="paragraph" w:styleId="Heading1">'
      '<w:name w:val="heading 1"/><w:pPr><w:outlineLvl w:val="0"/></w:pPr>'
      '</w:style>'
      '<w:style w:type="paragraph" w:styleId="Heading2">'
      '<w:name w:val="heading 2"/><w:pPr><w:outlineLvl w:val="1"/></w:pPr>'
      '</w:style>'
      '<w:style w:type="paragraph" w:styleId="Heading3">'
      '<w:name w:val="heading 3"/><w:pPr><w:outlineLvl w:val="2"/></w:pPr>'
      '</w:style>'
      '<w:style w:type="paragraph" w:styleId="Quote">'
      '<w:name w:val="Quote"/></w:style>'
      '<w:style w:type="paragraph" w:styleId="Code">'
      '<w:name w:val="Code"/></w:style>'
      '<w:style w:type="paragraph" w:styleId="ListParagraph">'
      '<w:name w:val="List Paragraph"/></w:style>'
      '</w:styles>';
}

/// The kind of a block that a paragraph of Word is.
final class _BlockKind {
  const _BlockKind(this.type, this.attributes);

  final String type;
  final Map<String, Object?>? attributes;
}

/// One piece of the text of a block that has a look of its own.
final class _Run {
  _Run(this.start, this.end, this.style, this.link);

  int start;
  int end;
  final TextStyle style;
  final String? link;

  /// Whether the run may be joined with the other one.
  bool canJoin(_Run other) =>
      other.start == end && other.style == style && other.link == link;
}

/// One relation of the parts of the package.
final class _Relation {
  const _Relation({
    required this.target,
    required this.type,
    required this.external,
  });

  final String target;
  final String type;
  final bool external;
}

/// The writer of the relations of the parts of the package.
final class _RelationWriter {
  final List<_Media> media = <_Media>[];
  final List<String> _links = <String>[];
  int _next = 1;

  /// The name of the relation of the link.
  String addLink(String target) {
    final id = 'rId${_next++}';
    _links.add(
      '<Relationship Id="$id" Type="http://schemas.openxmlformats.org/'
      'officeDocument/2006/relationships/hyperlink" Target="$target" '
      'TargetMode="External"/>',
    );
    return id;
  }

  /// The name of the relation of the picture.
  String addMedia(String name, List<int> data) {
    final id = 'rId${_next++}';
    media.add(_Media(name, data));
    _links.add(
      '<Relationship Id="$id" Type="http://schemas.openxmlformats.org/'
      'officeDocument/2006/relationships/image" Target="media/$name"/>',
    );
    return id;
  }

  /// The relations of the parts of the document.
  String toXml() {
    final buffer = StringBuffer()
      ..write('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n')
      ..write(
        '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/'
        'relationships">',
      )
      ..write(
        '<Relationship Id="rIdStyles" Type="http://schemas.openxmlformats.org/'
        'officeDocument/2006/relationships/styles" Target="styles.xml"/>',
      )
      ..write(
        '<Relationship Id="rIdNumbering" Type="http://schemas.openxmlformats.org/'
        'officeDocument/2006/relationships/numbering" '
        'Target="numbering.xml"/>',
      );
    for (final link in _links) {
      buffer.write(link);
    }
    buffer.write('</Relationships>');
    return buffer.toString();
  }
}

/// One picture of the package.
final class _Media {
  _Media(this.name, this.data);

  final String name;
  final List<int> data;
}
