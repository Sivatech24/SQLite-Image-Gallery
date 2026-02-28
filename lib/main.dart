import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import 'package:photo_view/photo_view.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      debugShowCheckedModeBanner: false,
      home: GalleryScreen(),
    );
  }
}

class MediaItem {
  final int id;
  final String fileName;
  final Uint8List thumbnail;

  MediaItem({
    required this.id,
    required this.fileName,
    required this.thumbnail,
  });

  factory MediaItem.fromMap(Map<String, dynamic> map) {
    return MediaItem(
      id: map['id'],
      fileName: map['file_name'] ?? '',
      thumbnail: map['thumbnail'] ?? Uint8List(0),
    );
  }
}

class GalleryScreen extends StatefulWidget {
  const GalleryScreen({super.key});

  @override
  State<GalleryScreen> createState() => _GalleryScreenState();
}

class _GalleryScreenState extends State<GalleryScreen> {
  Database? _db;
  final ScrollController _scrollController = ScrollController();

  final List<MediaItem> mediaList = [];
  bool isLoading = false;
  int offset = 0;
  final int limit = 60;

  @override
  void initState() {
    super.initState();
    initDatabase();

    _scrollController.addListener(() {
      if (_scrollController.position.pixels >
              _scrollController.position.maxScrollExtent - 500 &&
          !isLoading) {
        loadMore();
      }
    });
  }

  Future<void> initDatabase() async {
    final dir = await getApplicationDocumentsDirectory();
    final dbPath = join(dir.path, "media_android.db");

    if (!File(dbPath).existsSync()) {
      ByteData data =
          await rootBundle.load("assets/media_android.db");
      await File(dbPath).writeAsBytes(
          data.buffer.asUint8List());
    }

    _db = await openDatabase(dbPath);
    await loadMore();
  }

  Future<void> loadMore() async {
    if (_db == null || isLoading) return;

    setState(() => isLoading = true);

    final result = await _db!.rawQuery('''
      SELECT id, file_name, thumbnail
      FROM media
      ORDER BY created_at DESC
      LIMIT ? OFFSET ?
    ''', [limit, offset]);

    if (result.isNotEmpty) {
      mediaList.addAll(
          result.map((e) => MediaItem.fromMap(e)).toList());
      offset += limit;
    }

    setState(() => isLoading = false);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _db?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Image Gallery"),
        centerTitle: true,
      ),
      body: GridView.builder(
        controller: _scrollController,
        padding: const EdgeInsets.all(6),
        itemCount: mediaList.length + (isLoading ? 1 : 0),
        gridDelegate:
            const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3,
          crossAxisSpacing: 4,
          mainAxisSpacing: 4,
        ),
        itemBuilder: (context, index) {
          if (index >= mediaList.length) {
            return const Center(
                child: CircularProgressIndicator());
          }

          final media = mediaList[index];

          return GestureDetector(
            onTap: () async {
              final full = await _db!.query(
                'media',
                columns: ['file_name', 'image_data'],
                where: 'id = ?',
                whereArgs: [media.id],
              );

              if (full.isNotEmpty) {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => FullImageScreen(
                      name: full.first['file_name'] as String,
                      image: full.first['image_data']
                          as Uint8List,
                    ),
                  ),
                );
              }
            },
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.memory(
                media.thumbnail,
                fit: BoxFit.cover,
                gaplessPlayback: true,
                filterQuality: FilterQuality.low,
              ),
            ),
          );
        },
      ),
    );
  }
}

class FullImageScreen extends StatelessWidget {
  final String name;
  final Uint8List image;

  const FullImageScreen({
    super.key,
    required this.name,
    required this.image,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: Text(name),
        backgroundColor: const Color.fromARGB(255, 255, 255, 255),
      ),
      body: Center(
        child: PhotoView(
          imageProvider: MemoryImage(image),
          backgroundDecoration:
              const BoxDecoration(color: Color.fromARGB(255, 255, 255, 255)),
          minScale: PhotoViewComputedScale.contained,
          maxScale: PhotoViewComputedScale.covered * 3,
          initialScale: PhotoViewComputedScale.contained,
          heroAttributes: const PhotoViewHeroAttributes(tag: "imageHero"),
        ),
      ),
    );
  }
}