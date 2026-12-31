import 'dart:io';
import 'dart:convert';
import 'dart:ui' show Offset;
import 'package:archive/archive.dart';
import 'package:path_provider/path_provider.dart';
import '../models/note_document.dart';

class PptxExportService {
  static Future<File> exportToPptx(NoteDocument document) async {
    final archive = Archive();

    archive.addFile(
      ArchiveFile.string(
        '[Content_Types].xml',
        '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">
  <Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>
  <Default Extension="xml" ContentType="application/xml"/>
  <Override PartName="/ppt/presentation.xml" ContentType="application/vnd.openxmlformats-officedocument.presentationml.presentation.main+xml"/>
  <Override PartName="/ppt/slides/slide1.xml" ContentType="application/vnd.openxmlformats-officedocument.presentationml.slide+xml"/>
  <Override PartName="/ppt/slideLayouts/slideLayout1.xml" ContentType="application/vnd.openxmlformats-officedocument.presentationml.slideLayout+xml"/>
  <Override PartName="/ppt/slideMasters/slideMaster1.xml" ContentType="application/vnd.openxmlformats-officedocument.presentationml.slideMaster+xml"/>
</Types>''',
      ),
    );

    archive.addFile(
      ArchiveFile.string(
        '_rels/.rels',
        '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
  <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="ppt/presentation.xml"/>
</Relationships>''',
      ),
    );

    archive.addFile(
      ArchiveFile.string(
        'ppt/presentation.xml',
        '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<p:presentation xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships" xmlns:p="http://schemas.openxmlformats.org/presentationml/2006/main">
  <p:sldMasterIdLst>
    <p:sldMasterId id="2147483648" r:id="rId1"/>
  </p:sldMasterIdLst>
  <p:sldIdLst>
    <p:sldId id="256" r:id="rId2"/>
  </p:sldIdLst>
  <p:sldSz cx="12192000" cy="6858000"/>
  <p:notesSz cx="6858000" cy="9144000"/>
</p:presentation>''',
      ),
    );

    archive.addFile(
      ArchiveFile.string(
        'ppt/_rels/presentation.xml.rels',
        '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
  <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/slideMaster" Target="slideMasters/slideMaster1.xml"/>
  <Relationship Id="rId2" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/slide" Target="slides/slide1.xml"/>
</Relationships>''',
      ),
    );

    final sbShapes = StringBuffer();
    int idCounter = 2;

    for (final bolla in document.bolle) {
      idCounter++;
      final xEmu = (bolla.posizione.dx * 9525).toInt();
      final yEmu = (bolla.posizione.dy * 9525).toInt();
      final wEmu = (bolla.larghezza * 9525).toInt();
      final hEmu = (bolla.altezza * 9525).toInt();

      final text = bolla.testoRiconosciuto ?? 'Bolla ${bolla.id}';
      final safeText = const HtmlEscape().convert(text);

      sbShapes.write('''
    <p:sp>
      <p:nvSpPr>
        <p:cNvPr id="$idCounter" name="Bolla $idCounter"/>
        <p:cNvSpPr/>
        <p:nvPr/>
      </p:nvSpPr>
      <p:spPr>
        <a:xfrm>
          <a:off x="$xEmu" y="$yEmu"/>
          <a:ext cx="$wEmu" cy="$hEmu"/>
        </a:xfrm>
        <a:prstGeom prst="roundRect">
          <a:avLst/>
        </a:prstGeom>
        <a:solidFill>
          <a:srgbClr val="E8F0FE"/>
        </a:solidFill>
        <a:ln w="19050">
          <a:solidFill>
            <a:srgbClr val="4A90D9"/>
          </a:solidFill>
        </a:ln>
      </p:spPr>
      <p:txBody>
        <a:bodyPr wrap="square" lIns="91440" tIns="45720" rIns="91440" bIns="45720"/>
        <a:lstStyle/>
        <a:p>
          <a:r>
            <a:rPr lang="it-IT" sz="1400"/>
            <a:t>$safeText</a:t>
          </a:r>
        </a:p>
      </p:txBody>
    </p:sp>
''');
    }

    final recognized = document.strokeGlobaliTestoRiconosciuto;
    if (recognized != null && recognized.isNotEmpty) {
      idCounter++;
      final pos = document.strokeGlobaliTestoPosizione ?? Offset.zero;
      final safeText = const HtmlEscape().convert(recognized);
      sbShapes.write('''
    <p:sp><p:nvSpPr><p:cNvPr id="$idCounter" name="Riconoscimento manoscritto"/><p:cNvSpPr/><p:nvPr/></p:nvSpPr>
      <p:spPr><a:xfrm><a:off x="${(pos.dx * 9525).toInt()}" y="${(pos.dy * 9525).toInt()}"/><a:ext cx="2400000" cy="600000"/></a:xfrm><a:prstGeom prst="rect"><a:avLst/></a:prstGeom><a:noFill/></p:spPr>
      <p:txBody><a:bodyPr wrap="square"/><a:lstStyle/><a:p><a:r><a:rPr lang="it-IT" sz="1400"/><a:t>$safeText</a:t></a:r></a:p></p:txBody>
    </p:sp>
''');
    }

    // Add media objects (text boxes)
    for (final m in document.media) {
      if (m.testo.isNotEmpty) {
        idCounter++;
        final xEmu = (m.posizione.dx * 9525).toInt();
        final yEmu = (m.posizione.dy * 9525).toInt();
        final wEmu = (m.larghezza * 9525).toInt();
        final hEmu = (m.altezza * 9525).toInt();
        final safeText = const HtmlEscape().convert(m.testo);

        sbShapes.write('''
    <p:sp>
      <p:nvSpPr>
        <p:cNvPr id="$idCounter" name="Text $idCounter"/>
        <p:cNvSpPr/>
        <p:nvPr/>
      </p:nvSpPr>
      <p:spPr>
        <a:xfrm>
          <a:off x="$xEmu" y="$yEmu"/>
          <a:ext cx="$wEmu" cy="$hEmu"/>
        </a:xfrm>
        <a:prstGeom prst="rect">
          <a:avLst/>
        </a:prstGeom>
        <a:noFill/>
      </p:spPr>
      <p:txBody>
        <a:bodyPr wrap="square"/>
        <a:lstStyle/>
        <a:p>
          <a:r>
            <a:rPr lang="it-IT" sz="1600"/>
            <a:t>$safeText</a:t>
          </a:r>
        </a:p>
      </p:txBody>
    </p:sp>
''');
      }
    }

    archive.addFile(
      ArchiveFile.string(
        'ppt/slides/slide1.xml',
        '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<p:sld xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships" xmlns:p="http://schemas.openxmlformats.org/presentationml/2006/main">
  <p:cSld>
    <p:spTree>
      <p:nvGrpSpPr>
        <p:cNvPr id="1" name=""/>
        <p:cNvSpPr/>
        <p:nvPr/>
      </p:nvGrpSpPr>
      <p:grpSpPr>
        <a:xfrm>
          <a:off x="0" y="0"/>
          <a:ext cx="0" cy="0"/>
          <a:chOff x="0" y="0"/>
          <a:chExt cx="0" cy="0"/>
        </a:xfrm>
      </p:grpSpPr>
      ${sbShapes.toString()}
    </p:spTree>
  </p:cSld>
  <p:clrMapOvr>
    <a:masterClrMapping/>
  </p:clrMapOvr>
</p:sld>''',
      ),
    );

    archive.addFile(
      ArchiveFile.string(
        'ppt/slides/_rels/slide1.xml.rels',
        '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
  <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/slideLayout" Target="../slideLayouts/slideLayout1.xml"/>
</Relationships>''',
      ),
    );

    archive.addFile(
      ArchiveFile.string(
        'ppt/slideLayouts/slideLayout1.xml',
        '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<p:sldLayout xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships" xmlns:p="http://schemas.openxmlformats.org/presentationml/2006/main" type="blank" preserve="1">
  <p:cSld name="Blank">
    <p:spTree>
      <p:nvGrpSpPr>
        <p:cNvPr id="1" name=""/>
        <p:cNvSpPr/>
        <p:nvPr/>
      </p:nvGrpSpPr>
      <p:grpSpPr/>
    </p:spTree>
  </p:cSld>
</p:sldLayout>''',
      ),
    );

    archive.addFile(
      ArchiveFile.string(
        'ppt/slideLayouts/_rels/slideLayout1.xml.rels',
        '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
  <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/slideMaster" Target="../slideMasters/slideMaster1.xml"/>
</Relationships>''',
      ),
    );

    archive.addFile(
      ArchiveFile.string(
        'ppt/slideMasters/slideMaster1.xml',
        '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<p:sldMaster xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships" xmlns:p="http://schemas.openxmlformats.org/presentationml/2006/main">
  <p:cSld>
    <p:spTree>
      <p:nvGrpSpPr>
        <p:cNvPr id="1" name=""/>
        <p:cNvSpPr/>
        <p:nvPr/>
      </p:nvGrpSpPr>
      <p:grpSpPr/>
    </p:spTree>
  </p:cSld>
  <p:clrMap bg1="lt1" tx1="dk1" bg2="lt2" tx2="dk2" accent1="accent1" accent2="accent2" accent3="accent3" accent4="accent4" accent5="accent5" accent6="accent6" hlink="hlink" folHlink="folHlink"/>
  <p:sldLayoutIdLst>
    <p:sldLayoutId id="2147483649" r:id="rId1"/>
  </p:sldLayoutIdLst>
</p:sldMaster>''',
      ),
    );

    archive.addFile(
      ArchiveFile.string(
        'ppt/slideMasters/_rels/slideMaster1.xml.rels',
        '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
  <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/slideLayout" Target="../slideLayouts/slideLayout1.xml"/>
</Relationships>''',
      ),
    );

    // Encode Zip file
    final encoder = ZipEncoder();
    final bytes = encoder.encode(archive);

    final dir = await getTemporaryDirectory();
    final file = File(
      '${dir.path}/${document.titolo.replaceAll(RegExp(r'[^\w\s-]'), '_')}_${document.id}.pptx',
    );
    await file.writeAsBytes(bytes);
    return file;
  }
}
