import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:madebyhands/features/buyer/presentation/pages/story_detail_page.dart';
import 'package:madebyhands/features/stories/domain/story.dart';
import 'package:madebyhands/features/stories/domain/story_repository.dart';
import 'package:madebyhands/init_dependencies.dart';
import 'package:smooth_page_indicator/smooth_page_indicator.dart';

/// The "Interesting Facts & Stories" carousel shown on the buyer and creator
/// home screens. The entries are written by admins; the section hides itself
/// until at least one is published.
class StoriesSection extends StatefulWidget {
  final String title;
  final double height;

  const StoriesSection({
    super.key,
    this.title = 'Interesting Facts & Stories',
    this.height = 240,
  });

  @override
  State<StoriesSection> createState() => _StoriesSectionState();
}

class _StoriesSectionState extends State<StoriesSection> {
  Stream<List<Story>>? _stories;

  @override
  void initState() {
    super.initState();
    if (serviceLocator.isRegistered<StoryRepository>()) {
      _stories = serviceLocator<StoryRepository>().watchPublished();
    }
  }

  @override
  Widget build(BuildContext context) {
    final stream = _stories;
    if (stream == null) return const SizedBox.shrink();
    return StreamBuilder<List<Story>>(
      stream: stream,
      builder: (context, snapshot) {
        final stories = snapshot.data ?? const <Story>[];
        if (stories.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.title,
              style: GoogleFonts.montserrat(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF6B1D1D),
              ),
            ),
            const SizedBox(height: 10),
            // A new key restarts the carousel when entries are added or
            // removed, so the page position always matches the list.
            _StoryCarousel(
              key: ValueKey(stories.length),
              stories: stories,
              height: widget.height,
            ),
          ],
        );
      },
    );
  }
}

class _StoryCarousel extends StatefulWidget {
  final List<Story> stories;
  final double height;

  const _StoryCarousel({
    super.key,
    required this.stories,
    required this.height,
  });

  @override
  State<_StoryCarousel> createState() => _StoryCarouselState();
}

class _StoryCarouselState extends State<_StoryCarousel> {
  static const int _initialPageCycles = 1000;

  // Many entries scroll endlessly in both directions, so start in the middle
  // on a multiple of the length (entry 0). A single entry doesn't scroll.
  late final int _initialPage = widget.stories.length == 1
      ? 0
      : _initialPageCycles * widget.stories.length;
  late final PageController _controller = PageController(
    initialPage: _initialPage,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final stories = widget.stories;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: widget.height,
          child: PageView.builder(
            controller: _controller,
            // A single entry has nothing to swipe to.
            itemCount: stories.length == 1 ? 1 : null,
            itemBuilder: (context, index) =>
                _StoryCard(story: stories[index % stories.length]),
          ),
        ),
        if (stories.length > 1) ...[
          const SizedBox(height: 10),
          Center(
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, child) {
                final page = _controller.hasClients && _controller.page != null
                    ? _controller.page!
                    : _initialPage.toDouble();
                return AnimatedSmoothIndicator(
                  activeIndex: page.round() % stories.length,
                  count: stories.length,
                  effect: const ExpandingDotsEffect(
                    activeDotColor: Color(0xFF8B261D),
                    dotColor: Color(0xFFE2D0B5),
                    dotHeight: 7,
                    dotWidth: 7,
                    expansionFactor: 2.5,
                    spacing: 6,
                  ),
                );
              },
            ),
          ),
        ],
      ],
    );
  }
}

class _StoryCard extends StatelessWidget {
  final Story story;

  const _StoryCard({required this.story});

  void _open(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => StoryDetailPage(story: story)),
    );
  }

  Widget _fallbackImage() => Image.asset(
    'assets/main_page_elements/painting_main.png',
    fit: BoxFit.cover,
  );

  @override
  Widget build(BuildContext context) {
    final description = story.description;
    final descriptionStyle = GoogleFonts.montserrat(
      fontSize: 11.5,
      fontWeight: FontWeight.w400,
      color: Colors.white.withValues(alpha: 0.90),
      height: 1.3,
    );

    return Container(
      margin: const EdgeInsets.only(left: 2, top: 2, right: 14, bottom: 20),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFDF8),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF2A1208).withValues(alpha: 0.65),
            blurRadius: 12,
            spreadRadius: -2,
            offset: const Offset(6, 8),
          ),
          BoxShadow(
            color: const Color(0xFF2A1208).withValues(alpha: 0.80),
            blurRadius: 8,
            spreadRadius: -1,
            offset: const Offset(3, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: GestureDetector(
          onTap: () => _open(context),
          child: Stack(
            children: [
              Positioned.fill(
                child: story.imageUrl.startsWith('http')
                    ? Image.network(
                        story.imageUrl,
                        cacheWidth: 900,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => _fallbackImage(),
                      )
                    : _fallbackImage(),
              ),
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.transparent,
                        Colors.black.withValues(alpha: 0.20),
                        Colors.black.withValues(alpha: 0.80),
                      ],
                      stops: const [0.4, 0.65, 1.0],
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 16,
                right: 16,
                bottom: 16,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    var isOverflowing = false;
                    if (description.isNotEmpty) {
                      final painter = TextPainter(
                        text: TextSpan(
                          text: description,
                          style: descriptionStyle,
                        ),
                        maxLines: 2,
                        textDirection: TextDirection.ltr,
                      )..layout(maxWidth: constraints.maxWidth);
                      isOverflowing = painter.didExceedMaxLines;
                    }
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          story.title,
                          style: GoogleFonts.montserrat(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                            height: 1.2,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (description.isNotEmpty) ...[
                          const SizedBox(height: 3),
                          Text(
                            description,
                            style: descriptionStyle,
                            maxLines: 2,
                            overflow: TextOverflow.clip,
                          ),
                          if (isOverflowing) ...[
                            const SizedBox(height: 4),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'Read More',
                                  style: GoogleFonts.montserrat(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.bold,
                                    color: const Color(0xFFE2D0B5),
                                    decoration: TextDecoration.underline,
                                    decorationColor: const Color(0xFFE2D0B5),
                                  ),
                                ),
                                const SizedBox(width: 2),
                                const Icon(
                                  Icons.chevron_right_rounded,
                                  size: 14,
                                  color: Color(0xFFE2D0B5),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
