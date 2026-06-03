import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:lottie/lottie.dart';

import '../../services/translation_service.dart';
import 'package:tidy_town/services/route_observer.dart';

enum _SchoolView { story, sorting }

class _StorySlide {
  final String textKey;
  final String imagePath;

  const _StorySlide({required this.textKey, required this.imagePath});
}

class SchoolWasteSortingGame extends StatefulWidget {
  const SchoolWasteSortingGame({super.key});

  @override
  State<SchoolWasteSortingGame> createState() => _SchoolWasteSortingGameState();
}

class _SchoolWasteSortingGameState extends State<SchoolWasteSortingGame>
    with TickerProviderStateMixin, RouteAware {
  FlutterTts _tts = FlutterTts();
  final TranslationService _translationService = TranslationService();

  int score = 0;
  int currentStageIndex = 0;
  int currentItemIndex = 0;
  bool showFeedback = false;
  bool isCorrectAnswer = false;
  bool showCelebration = false;
  bool showSad = false;
  bool _isDraggingItem = false;
  bool _completionDialogShown = false;
  late final AnimationController _celebrationController;
  late final AnimationController _shakeController;

  _SchoolView _view = _SchoolView.story;
  List<_StorySlide> _storySlides = const [];
  int _storySlideIndex = 0;
  VoidCallback? _onStoryDone;

  final String _mayaCorrectImage = 'assets/images/School_maya_thumbs_up.png';
  final String _mayaWrongImage = 'assets/images/School_maya_disappointed.png';
  final String _mayaIntroImage = 'assets/images/maya_and_cleaning_party.png';
  final String _classroomStoryImage = 'assets/images/dirty_school.png';
  final String _finalStoryImage = 'assets/images/School_clean.png';

  final List<_SchoolStage> _stages = const [
    _SchoolStage(
      titleKey: 'Classroom Cleanup',
      promptKey: 'Classroom time! Drag each item into the right bin.',
      storyImage: 'assets/images/dirty_school.png',
      questionImage: 'assets/images/school_cleaning_questions.png',
      items: [
        {
          'nameKey': 'Apple Core',
          'image': 'assets/images/game/apple_core.png',
          'correctBin': 'compost',
          'descriptionKey':
              'An apple core from snack time can break down into compost.',
        },
        {
          'nameKey': 'Paper Napkin',
          'image': 'assets/images/game/paper_napkin.png',
          'correctBin': 'compost',
          'descriptionKey':
              'A used paper napkin from art class can go to compost.',
        },
        {
          'nameKey': 'Plastic Water Bottle',
          'image': 'assets/images/game/plastic_bottle.png',
          'correctBin': 'recycle',
          'descriptionKey':
              'An empty plastic water bottle from the classroom can be recycled.',
        },
        {
          'nameKey': 'Candy Wrapper',
          'image': 'assets/images/game/candy_wrapper.png',
          'correctBin': 'landfill',
          'descriptionKey':
              'Candy wrappers from the classroom go to landfill.',
        },
      ],
    ),
    _SchoolStage(
      titleKey: 'Cafeteria Cleanup',
      promptKey: 'Lunch is over! Sort each cafeteria item properly.',
      storyImage: 'assets/images/Cafetaria_dirty.png',
      questionImage: 'assets/images/cafetaria_cleaning_questions.png',
      items: [
        {
          'nameKey': 'Banana Peel',
          'image': 'assets/images/game/banana_peel.png',
          'correctBin': 'compost',
          'descriptionKey': 'A banana peel from lunch belongs in compost.',
        },
        {
          'nameKey': 'Fruit Peels',
          'image': 'assets/images/game/fruit_peels.png',
          'correctBin': 'compost',
          'descriptionKey': 'Fruit peels from the cafeteria can become compost.',
        },
        {
          'nameKey': 'Cardboard Lunch Tray',
          'image': 'assets/images/game/cardboard_box.png',
          'correctBin': 'recycle',
          'descriptionKey': 'A clean cardboard tray can be recycled.',
        },
        {
          'nameKey': 'Plastic Straw',
          'image': 'assets/images/game/plastic_straw.png',
          'correctBin': 'landfill',
          'descriptionKey': 'Plastic straws are too small to recycle and go to landfill.',
        },
      ],
    ),
    _SchoolStage(
      titleKey: 'Playground Cleanup',
      promptKey: 'Last stop! Sort the playground waste.',
      storyImage: 'assets/images/playground_dirty.png',
      questionImage: 'assets/images/playground_cleaning_questions.png',
      items: [
        {
          'nameKey': 'Newspaper',
          'image': 'assets/images/game/newspaper.png',
          'correctBin': 'recycle',
          'descriptionKey': 'Old newspaper from the playground can be recycled.',
        },
        {
          'nameKey': 'Aluminum Can',
          'image': 'assets/images/game/aluminum_can.png',
          'correctBin': 'recycle',
          'descriptionKey': 'An empty aluminum can can be recycled again and again.',
        },
        {
          'nameKey': 'Broken Glass',
          'image': 'assets/images/game/broken_glass.png',
          'correctBin': 'landfill',
          'descriptionKey':
              'Broken glass on the playground should go to landfill for safety.',
        },
        {
          'nameKey': 'Plastic Carry Bag',
          'image': 'assets/images/game/plastic_bag.png',
          'correctBin': 'landfill',
          'descriptionKey':
              'A torn plastic bag from the playground belongs in landfill.',
        },
      ],
    ),
  ];

  List<Map<String, dynamic>> _shuffledItems = [];

  int get _totalItems =>
      _stages.fold<int>(0, (sum, stage) => sum + stage.items.length);

  List<Map<String, dynamic>> get currentItems {
    return _shuffledItems
        .map(
          (item) => {
            'name': _translationService.translate(item['nameKey']),
            'image': item['image'],
            'correctBin': item['correctBin'],
            'description': _translationService.translate(
              item['descriptionKey'],
            ),
          },
        )
        .toList();
  }

  @override
  void initState() {
    super.initState();
    _celebrationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    );
    _shakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _prepareStage(0);
    _startIntroStory();
  }

  Future<void> _startIntroStory() async {
    await _initializeTts();
    if (!mounted) {
      return;
    }
    _showStorySlides(
      slides: [
        _StorySlide(
          imagePath: _mayaIntroImage,
          textKey:
              "Hi! I'm Maya! 👋\nOur school cleanup club is meeting today!\n\nWill you help me sort the waste we find around school?",
        ),
        _StorySlide(
          imagePath: _classroomStoryImage,
          textKey:
              "Let's start in the classroom — that's where we learn and snack!",
        ),
        _StorySlide(
          imagePath: _classroomStoryImage,
          textKey: "Oh no, look at all this!\nLet's sort it properly.",
        ),
      ],
      onDone: () {
        _tts.stop();
        setState(() {
          _view = _SchoolView.sorting;
        });
      },
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route is PageRoute) {
      routeObserver.subscribe(this, route);
    }
  }

  @override
  void didPushNext() {
    _tts.stop();
  }

  Future<void> _initializeTts() async {
    _tts = FlutterTts();
    try {
      await _tts.setLanguage(_translationService.isSpanish ? 'es-ES' : 'en-US');
      await _tts.setSpeechRate(0.38);
      await _tts.setVolume(1.0);
      await _tts.setPitch(1.25);
      try {
        await _tts.awaitSpeakCompletion(true);
      } catch (_) {}
    } catch (_) {}
  }

  Future<void> _speakText(String text) async {
    try {
      await _tts.setLanguage(_translationService.isSpanish ? 'es-ES' : 'en-US');
      await _tts.setSpeechRate(0.38);
      await _tts.setPitch(1.25);
      await _tts.speak(text);
    } catch (_) {}
  }

  Future<void> _speakCurrentStorySlide() async {
    if (_view != _SchoolView.story || _storySlides.isEmpty) {
      return;
    }
    try {
      await _tts.stop();
      await _speakText(
        _translationService.translate(_storySlides[_storySlideIndex].textKey),
      );
    } catch (_) {}
  }

  Future<void> _handleLanguageToggle() async {
    setState(() {
      _translationService.toggleLanguage();
    });
    await _initializeTts();
    if (_view == _SchoolView.story) {
      await _speakCurrentStorySlide();
    }
  }

  Future<void> _speakTapText(String text) async {
    await _speakText(text);
  }

  void _prepareStage(int stageIndex) {
    currentStageIndex = stageIndex;
    currentItemIndex = 0;
    _shuffledItems = List.from(_stages[stageIndex].items);
    _shuffledItems.shuffle();
  }

  void _showStorySlides({
    required List<_StorySlide> slides,
    required VoidCallback onDone,
  }) {
    setState(() {
      _view = _SchoolView.story;
      _storySlides = slides;
      _storySlideIndex = 0;
      _onStoryDone = onDone;
    });
    _speakCurrentStorySlide();
  }

  Future<void> _advanceStorySlide() async {
    if (_view != _SchoolView.story || _storySlides.isEmpty) {
      return;
    }
    await _tts.stop();
    if (_storySlideIndex + 1 < _storySlides.length) {
      setState(() {
        _storySlideIndex++;
      });
      await _speakCurrentStorySlide();
      return;
    }

    _onStoryDone?.call();
  }

  void _handleAnswer(String selectedBin) {
    final currentItem = currentItems[currentItemIndex];
    final correctBin = currentItem['correctBin'];

    setState(() {
      showFeedback = true;
      isCorrectAnswer = selectedBin == correctBin;
      if (isCorrectAnswer) {
        score++;
        showCelebration = true;
        _celebrationController.forward(from: 0.0);
      } else {
        showSad = true;
        _shakeController.forward(from: 0.0);
      }
    });

    if (isCorrectAnswer) {
      SystemSound.play(SystemSoundType.click);
      _speakText(_translationService.translate("That's right!"));
    } else {
      SystemSound.play(SystemSoundType.alert);
      _speakText(_translationService.translate('Oops wrong!'));
    }

    Future.delayed(const Duration(milliseconds: 2000), () {
      if (!mounted) {
        return;
      }

      setState(() {
        showFeedback = false;
        showCelebration = false;
        showSad = false;
        currentItemIndex++;
      });

      if (currentItemIndex >= currentItems.length) {
        _handleStageComplete();
      }
    });
  }

  void _handleStageComplete() {
    if (currentStageIndex + 1 < _stages.length) {
      _prepareStage(currentStageIndex + 1);
      final nextStage = _stages[currentStageIndex];
      final slideText =
          currentStageIndex == 1
              ? 'Next, the cafeteria! Lunch leftovers need sorting too.'
              : 'Last stop — the playground! Almost done!';

      _showStorySlides(
        slides: [
          _StorySlide(imagePath: nextStage.storyImage, textKey: slideText),
        ],
        onDone: () {
          _tts.stop();
          setState(() {
            _view = _SchoolView.sorting;
          });
        },
      );
      return;
    }

    _showStorySlides(
      slides: [
        _StorySlide(
          imagePath: _finalStoryImage,
          textKey:
              "Amazing! The whole school is clean!\nYou're a waste sorting superstar!",
        ),
      ],
      onDone: _showCompletionDialog,
    );
  }

  void _showCompletionDialog() {
    if (_completionDialogShown) {
      return;
    }
    _completionDialogShown = true;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text(_translationService.translate('🏫 School Cleaned!')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Image.asset(
                _finalStoryImage,
                height: 100,
                errorBuilder: (context, error, stackTrace) {
                  return const Icon(
                    Icons.sentiment_very_satisfied,
                    size: 60,
                    color: Colors.green,
                  );
                },
              ),
              const SizedBox(height: 16),
              Text(
                '${_translationService.translate("Amazing! The whole school is clean! You're a waste sorting superstar!")}\n\n${_translationService.translate('Score: ')}$score/$_totalItems',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 16),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                Navigator.of(context).pop();
              },
              child: Text(_translationService.translate('Back to Games')),
            ),
          ],
        );
      },
    );
  }

  @override
  void dispose() {
    routeObserver.unsubscribe(this);
    _tts.stop();
    _celebrationController.dispose();
    _shakeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final stage = _stages[currentStageIndex];
    final showSorting = _view == _SchoolView.sorting;
    final currentItem = showSorting ? currentItems[currentItemIndex] : null;
    final binImages = {
      'compost': 'assets/images/game/bin_green.png',
      'recycle': 'assets/images/game/bin_yellow.png',
      'landfill': 'assets/images/game/bin_red.png',
    };
    final binOrder = ['compost', 'recycle', 'landfill'];
    final completedBeforeStage = _stages
        .take(currentStageIndex)
        .fold<int>(0, (sum, s) => sum + s.items.length);
    final isFinalStory =
        !showSorting &&
        currentStageIndex == _stages.length - 1 &&
        currentItemIndex >= _shuffledItems.length;
    final progressValue =
        showSorting
            ? (completedBeforeStage + currentItemIndex) / _totalItems
            : isFinalStory
            ? 1.0
            : completedBeforeStage / _totalItems;

    return Scaffold(
      body: Stack(
        children: [
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFFB3D9FF), Color(0xFFE8F4FF)],
              ),
            ),
            child: SafeArea(
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        IconButton(
                          onPressed: () => Navigator.pop(context),
                          icon: const Icon(
                            Icons.arrow_back,
                            color: Colors.white,
                          ),
                          style: IconButton.styleFrom(
                            backgroundColor: Colors.black.withValues(
                              alpha: 0.3,
                            ),
                          ),
                        ),
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.9),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            '${_translationService.translate('Score: ')}$score/$_totalItems',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: Colors.black87,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          onPressed: () {
                            _handleLanguageToggle();
                          },
                          icon: Icon(
                            _translationService.isSpanish
                                ? Icons.language
                                : Icons.translate,
                            color: Colors.white,
                          ),
                          style: IconButton.styleFrom(
                            backgroundColor: Colors.indigo.withValues(
                              alpha: 0.75,
                            ),
                          ),
                          tooltip:
                              _translationService.isSpanish
                                  ? 'Switch to English'
                                  : 'Cambiar a Español',
                        ),
                      ],
                    ),
                  ),
                  Container(
                    margin: const EdgeInsets.symmetric(horizontal: 16),
                    child: LinearProgressIndicator(
                      value: progressValue,
                      backgroundColor: Colors.white.withValues(alpha: 0.5),
                      valueColor: const AlwaysStoppedAnimation<Color>(
                        Colors.indigo,
                      ),
                      minHeight: 6,
                    ),
                  ),
                  if (showSorting && currentItem != null) ...[
                    Expanded(
                      child: Row(
                        children: [
                          Expanded(
                            flex: 3,
                            child: Container(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                children: [
                                  Expanded(
                                    flex: 3,
                                    child: _buildImageCard(
                                      imagePath:
                                          showFeedback
                                              ? (isCorrectAnswer
                                                  ? _mayaCorrectImage
                                                  : _mayaWrongImage)
                                              : stage.questionImage,
                                      fallbackIcon:
                                          showFeedback
                                              ? (isCorrectAnswer
                                                  ? Icons
                                                      .sentiment_very_satisfied
                                                  : Icons
                                                      .sentiment_dissatisfied)
                                              : Icons.person,
                                      fallbackColor:
                                          showFeedback
                                              ? (isCorrectAnswer
                                                  ? Colors.green
                                                  : Colors.orange)
                                              : Colors.indigo,
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  _buildSpeechBubble(
                                    _translationService.translate(
                                      showFeedback
                                          ? (isCorrectAnswer
                                              ? "Hurray right! That's exactly where it belongs!"
                                              : "Sorry it is wrong! But don't worry, let's try the next one!")
                                          : stage.promptKey,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          Expanded(
                            flex: 2,
                            child: Container(
                              padding: const EdgeInsets.all(16),
                              child: Container(
                                padding: const EdgeInsets.all(20),
                                decoration: _cardDecoration(),
                                child: Column(
                                  children: [
                                    Expanded(
                                      flex: 4,
                                      child: Draggable<Map<String, dynamic>>(
                                        data: currentItem,
                                        dragAnchorStrategy:
                                            pointerDragAnchorStrategy,
                                        onDragStarted: () {
                                          setState(() {
                                            _isDraggingItem = true;
                                          });
                                        },
                                        onDragEnd: (_) {
                                          setState(() {
                                            _isDraggingItem = false;
                                          });
                                        },
                                        onDraggableCanceled: (_, __) {
                                          setState(() {
                                            _isDraggingItem = false;
                                          });
                                        },
                                        feedback: Material(
                                          elevation: 4,
                                          borderRadius: BorderRadius.circular(
                                            16,
                                          ),
                                          child: _buildItemImage(
                                            currentItem,
                                            200,
                                          ),
                                        ),
                                        childWhenDragging: Opacity(
                                          opacity: 0.3,
                                          child: _buildItemImage(
                                            currentItem,
                                            320,
                                          ),
                                        ),
                                        child: GestureDetector(
                                          onTap:
                                              () => _speakTapText(
                                                currentItem['name'],
                                              ),
                                          child: _buildItemImage(
                                            currentItem,
                                            320,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      currentItem['name'],
                                      style: const TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.black87,
                                      ),
                                      textAlign: TextAlign.center,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (!showFeedback)
                      Padding(
                        padding: const EdgeInsets.only(
                          bottom: 20.0,
                          left: 16,
                          right: 16,
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children:
                              binOrder.map((binType) {
                                return Expanded(
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6.0,
                                    ),
                                    child: DragTarget<Map<String, dynamic>>(
                                      builder: (
                                        context,
                                        candidateItems,
                                        rejectedItems,
                                      ) {
                                        final label = _translationService
                                            .translate(
                                              binType == 'recycle'
                                                  ? 'Recycle'
                                                  : binType == 'compost'
                                                  ? 'Compost'
                                                  : 'Landfill',
                                            );

                                        return GestureDetector(
                                          onTap:
                                              _isDraggingItem
                                                  ? null
                                                  : () => _speakTapText(label),
                                          child: Stack(
                                            alignment: Alignment.center,
                                            children: [
                                              Image.asset(
                                                binImages[binType]!,
                                                width: 250,
                                                height: 380,
                                                fit: BoxFit.contain,
                                              ),
                                              Positioned(
                                                bottom: 14,
                                                child: Container(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 14,
                                                        vertical: 8,
                                                      ),
                                                  decoration: BoxDecoration(
                                                    color: Colors.white
                                                        .withValues(alpha: 0.9),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          14,
                                                        ),
                                                    border: Border.all(
                                                      color: Colors.black
                                                          .withValues(
                                                            alpha: 0.15,
                                                          ),
                                                    ),
                                                  ),
                                                  child: Text(
                                                    label,
                                                    style: const TextStyle(
                                                      fontWeight:
                                                          FontWeight.w800,
                                                      fontSize: 18,
                                                      color: Colors.black87,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        );
                                      },
                                      onWillAcceptWithDetails: (item) => true,
                                      onAcceptWithDetails:
                                          (item) => _handleAnswer(binType),
                                    ),
                                  ),
                                );
                              }).toList(),
                        ),
                      ),
                  ] else
                    Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: _advanceStorySlide,
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            children: [
                              Expanded(
                                flex: 3,
                                child: _buildImageCard(
                                  imagePath:
                                      _storySlides.isNotEmpty
                                          ? _storySlides[_storySlideIndex]
                                              .imagePath
                                          : _mayaIntroImage,
                                  fallbackIcon: Icons.school,
                                  fallbackColor: Colors.indigo,
                                ),
                              ),
                              const SizedBox(height: 16),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(16),
                                decoration: _cardDecoration(),
                                child: Column(
                                  children: [
                                    Text(
                                      _translationService.translate(
                                        _storySlides.isNotEmpty
                                            ? _storySlides[_storySlideIndex]
                                                .textKey
                                            : '',
                                      ),
                                      style: const TextStyle(
                                        fontSize: 20,
                                        color: Colors.black87,
                                      ),
                                      textAlign: TextAlign.center,
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      _translationService.translate(
                                        '(Tap anywhere to continue)',
                                      ),
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: Colors.grey.shade700,
                                      ),
                                      textAlign: TextAlign.center,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (showCelebration)
            Positioned.fill(
              child: Container(
                color: Colors.white,
                child: Center(
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      SizedBox.expand(
                        child: Lottie.asset(
                          'assets/animations/confetti.json',
                          fit: BoxFit.cover,
                          repeat: false,
                        ),
                      ),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Image.asset(
                            _mayaCorrectImage,
                            width: 380,
                            height: 380,
                            fit: BoxFit.contain,
                          ),
                          const SizedBox(height: 16),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 32,
                              vertical: 24,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.green.shade400.withValues(
                                alpha: 0.95,
                              ),
                              borderRadius: BorderRadius.circular(32),
                            ),
                            child: Text(
                              _translationService.translate('Hurray right!'),
                              style: const TextStyle(
                                fontSize: 36,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                                fontFamily: 'ComicNeue',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          if (showSad)
            Positioned.fill(
              child: Container(
                color: Colors.red.shade400.withValues(alpha: 0.95),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Image.asset(
                        _mayaWrongImage,
                        width: 380,
                        height: 380,
                        fit: BoxFit.contain,
                      ),
                      const SizedBox(height: 16),
                      Lottie.asset(
                        'assets/animations/sad.json',
                        width: 300,
                        height: 300,
                        fit: BoxFit.contain,
                        repeat: false,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        _translationService.translate('Oops wrong!!'),
                        style: const TextStyle(
                          fontSize: 32,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                          fontFamily: 'ComicNeue',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildImageCard({
    required String imagePath,
    required IconData fallbackIcon,
    required Color fallbackColor,
  }) {
    return Container(
      width: double.infinity,
      decoration: _cardDecoration(),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Image.asset(
          imagePath,
          fit: BoxFit.contain,
          errorBuilder: (context, error, stackTrace) {
            return Container(
              color: fallbackColor,
              child: Icon(fallbackIcon, size: 80, color: Colors.white),
            );
          },
        ),
      ),
    );
  }

  Widget _buildSpeechBubble(String text) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          color: Colors.black87,
        ),
        textAlign: TextAlign.center,
      ),
    );
  }

  Widget _buildItemImage(Map<String, dynamic> currentItem, double size) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Colors.grey.shade100,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Image.asset(
          currentItem['image'],
          fit: BoxFit.contain,
          errorBuilder: (context, error, stackTrace) {
            return Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.eco, size: 60, color: Colors.grey.shade400),
                const SizedBox(height: 8),
                Text(
                  currentItem['name'],
                  style: TextStyle(
                    color: Colors.grey.shade600,
                    fontWeight: FontWeight.bold,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  BoxDecoration _cardDecoration() {
    return BoxDecoration(
      color: Colors.white.withValues(alpha: 0.95),
      borderRadius: BorderRadius.circular(20),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.12),
          blurRadius: 8,
          offset: const Offset(0, 4),
        ),
      ],
    );
  }
}

class _SchoolStage {
  final String titleKey;
  final String promptKey;
  final String storyImage;
  final String questionImage;
  final List<Map<String, dynamic>> items;

  const _SchoolStage({
    required this.titleKey,
    required this.promptKey,
    required this.storyImage,
    required this.questionImage,
    required this.items,
  });
}
