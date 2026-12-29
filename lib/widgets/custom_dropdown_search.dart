import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import '../utils/app_theme.dart';
import '../utils/app_localizations.dart';

class CustomDropdownSearch extends StatefulWidget {
  final String label;
  final String? hint;
  final List<String>? dropdownItems;
  final Map<String, String>?
      dropdownMap; // Map of database ID (value) to Display Name (label)
  final String? value;
  final ValueChanged<String?>? onChanged;
  final FormFieldValidator<String>? validator;
  final bool requiredMark;
  final bool clearOnSelect;
  final bool isEnabled;
  final double height;
  final Color? borderColor;
  final Color? focusedBorderColor;
  final double? borderWidth;
  final double? focusedBorderWidth;
  final Color? fillColor;
  final Color? popupBgColor;
  final double? hintFontSize;
  final double? menuWidth;
  final bool allowFreeText;
  final bool readOnly;
  final int? maxLength;
  final List<TextInputFormatter>? inputFormatters;
  final String? emptyMessage;
  final Set<String>? disabledKeys;
  final String? disabledItemMessage;
  final AutovalidateMode? autovalidateMode;

  const CustomDropdownSearch({
    super.key,
    required this.label,
    this.hint,
    this.dropdownItems,
    this.dropdownMap,
    this.value,
    this.onChanged,
    this.validator,
    this.requiredMark = false,
    this.clearOnSelect = false,
    this.isEnabled = true,
    this.height = 52,
    this.borderColor,
    this.focusedBorderColor,
    this.borderWidth,
    this.focusedBorderWidth,
    this.fillColor,
    this.popupBgColor,
    this.hintFontSize,
    this.menuWidth,
    this.allowFreeText = false,
    this.readOnly = false,
    this.maxLength = 60,
    this.inputFormatters,
    this.emptyMessage,
    this.disabledKeys,
    this.disabledItemMessage,
    this.autovalidateMode,
  });

  static bool get isOpen =>
      _CustomDropdownSearchState._closeActiveDropdown != null;

  @override
  State<CustomDropdownSearch> createState() => _CustomDropdownSearchState();
}

class _CustomDropdownSearchState extends State<CustomDropdownSearch>
    with WidgetsBindingObserver {
  static VoidCallback? _closeActiveDropdown;

  final _groupId = Object();
  OverlayEntry? _overlayEntry;
  final _layerLink = LayerLink();
  final _fieldKey = GlobalKey<FormFieldState<String>>();

  /// Controller for inline search typing in the main input field.
  late TextEditingController _textEditingController;
  final FocusNode _searchFocusNode = FocusNode();
  final FocusNode _mainFocusNode = FocusNode();
  final ScrollController _scrollController = ScrollController();

  List<MapEntry<String, String>> _filteredItems = [];
  int _highlightedIndex = 0;
  bool _isSelecting = false;
  bool _hasInteracted = false;
  bool _hadFocus = false;
  String? _lastCommittedValue;

  Map<String, String> get _allEntries {
    if (widget.dropdownMap != null) {
      return widget.dropdownMap!;
    } else if (widget.dropdownItems != null) {
      return {for (var item in widget.dropdownItems!) item: item};
    }
    return {};
  }

  /// Resolves the localized display string for [val], supporting exact match,
  /// case-insensitive match, and prefix matching (e.g. 'Once Daily' -> 'Once Daily (1x/day)').
  String _getDisplayValue(String? val) {
    if (val == null || val.isEmpty) return '';
    if (_allEntries.containsKey(val)) {
      return _allEntries[val]!;
    }
    final lower = val.trim().toLowerCase();
    for (final entry in _allEntries.entries) {
      if (entry.key.trim().toLowerCase() == lower) {
        return entry.value;
      }
    }
    for (final entry in _allEntries.entries) {
      final keyLower = entry.key.trim().toLowerCase();
      if (keyLower.startsWith(lower) || lower.startsWith(keyLower)) {
        return entry.value;
      }
    }
    return val;
  }

  /// Returns the effective placeholder text.
  /// Priority: explicit hint → auto-derived from label → generic fallback.
  String get _effectiveHint {
    if (widget.hint != null && widget.hint!.isNotEmpty) return widget.hint!;
    if (widget.label.isNotEmpty) {
      final lower = widget.label.toLowerCase();
      // If the label already starts with 'select', use it directly
      if (lower.startsWith('select')) {
        return '${context.tr('select', fallback: 'Select')} ${widget.label.substring(6).trim()}';
      }
      return '${context.tr('select', fallback: 'Select')} ${widget.label}';
    }
    return '${context.tr('select', fallback: 'Select')}...';
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    _filteredItems = _allEntries.entries.toList();
    _lastCommittedValue = widget.value;

    final displayValue = _getDisplayValue(widget.value);
    _textEditingController = TextEditingController(text: displayValue);

    _searchFocusNode.onKeyEvent = (node, event) => _handleKey(event);
    _mainFocusNode.onKeyEvent = (node, event) => _handleKey(event);
    _searchFocusNode.addListener(_onFocusChange);
    _mainFocusNode.addListener(_onFocusChange);
  }

  void _onFocusChange() {
    if (_isSelecting) return;
    final hasFocus = _searchFocusNode.hasFocus || _mainFocusNode.hasFocus;
    if (_hadFocus && !hasFocus && _hasInteracted) {
      if (_fieldKey.currentState != null) {
        _validateAndSyncInput(_fieldKey.currentState!);
      }
    }
    _hadFocus = hasFocus;
    if (mounted) {
      setState(() {});
    }
  }

  void _validateAndSyncInput(FormFieldState<String> field) {
    if (_isSelecting) return;
    if (widget.allowFreeText) {
      final text = _textEditingController.text.trim();
      final valToSync = text.isEmpty ? null : text;
      if (valToSync != field.value) {
        field.didChange(valToSync);
        widget.onChanged?.call(valToSync);
      }
      return;
    }

    final text = _textEditingController.text.trim();

    if (text.isEmpty) {
      field.didChange(null);
      if (_lastCommittedValue != null && _lastCommittedValue!.isNotEmpty) {
        _lastCommittedValue = null;
        widget.onChanged?.call(null);
      }
      return;
    }

    MapEntry<String, String>? matchedEntry;
    for (final entry in _allEntries.entries) {
      if (entry.key.toLowerCase() == text.toLowerCase() ||
          entry.value.toLowerCase() == text.toLowerCase()) {
        matchedEntry = entry;
        break;
      }
    }

    if (matchedEntry != null) {
      if (widget.disabledKeys?.contains(matchedEntry.key) == true) {
        _textEditingController.clear();
        field.didChange(null);
        if (_lastCommittedValue != null && _lastCommittedValue!.isNotEmpty) {
          _lastCommittedValue = null;
          widget.onChanged?.call(null);
        }
        final msg = widget.disabledItemMessage ??
            '${matchedEntry.key} is occupied and unavailable for conflicting schedules.';
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(msg),
            backgroundColor: Colors.red.shade700,
            duration: const Duration(seconds: 3),
          ),
        );
        return;
      }
      if (_lastCommittedValue != matchedEntry.key) {
        _lastCommittedValue = matchedEntry.key;
        field.didChange(matchedEntry.key);
        if (widget.clearOnSelect) {
          _textEditingController.clear();
          _lastCommittedValue = null;
        } else {
          _textEditingController.text = matchedEntry.value;
        }
        widget.onChanged?.call(matchedEntry.key);
      } else {
        if (!widget.clearOnSelect && _textEditingController.text != matchedEntry.value) {
          _textEditingController.text = matchedEntry.value;
        }
      }
    } else {
      _textEditingController.clear();
      field.didChange(null);
      if (_lastCommittedValue != null && _lastCommittedValue!.isNotEmpty) {
        _lastCommittedValue = null;
        widget.onChanged?.call(null);
      }
      _filteredItems = _allEntries.entries.toList();
    }
  }

  void _safeMarkOverlayNeedsBuild() {
    if (_overlayEntry == null || !_overlayEntry!.mounted) return;
    final phase = SchedulerBinding.instance.schedulerPhase;
    if (phase == SchedulerPhase.persistentCallbacks ||
        phase == SchedulerPhase.midFrameMicrotasks) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted && _overlayEntry != null && _overlayEntry!.mounted) {
          _overlayEntry!.markNeedsBuild();
        }
      });
    } else {
      _overlayEntry!.markNeedsBuild();
    }
  }

  /// Called by the framework when window metrics change (e.g. keyboard
  /// opens or closes). Rebuilds the overlay so it can reposition.
  @override
  void didChangeMetrics() {
    // Rebuild overlay so it can reposition when keyboard opens/closes.
    _safeMarkOverlayNeedsBuild();
  }

  KeyEventResult _handleKey(KeyEvent event) {
    if (_overlayEntry == null || !_overlayEntry!.mounted) return KeyEventResult.ignored;

    if (event is KeyDownEvent || event is KeyRepeatEvent) {
      if (event.logicalKey == LogicalKeyboardKey.arrowDown) {
        if (_highlightedIndex < _filteredItems.length - 1) {
          _highlightedIndex++;
          _scrollToHighlight();
          _safeMarkOverlayNeedsBuild();
        }
        return KeyEventResult.handled;
      } else if (event.logicalKey == LogicalKeyboardKey.arrowUp) {
        if (_highlightedIndex > 0) {
          _highlightedIndex--;
          _scrollToHighlight();
          _safeMarkOverlayNeedsBuild();
        }
        return KeyEventResult.handled;
      } else if (event.logicalKey == LogicalKeyboardKey.enter) {
        if (_filteredItems.isNotEmpty &&
            _highlightedIndex >= 0 &&
            _highlightedIndex < _filteredItems.length) {
          final item = _filteredItems[_highlightedIndex];
          if (widget.disabledKeys?.contains(item.key) == true) {
            return KeyEventResult.handled;
          }
          if (_fieldKey.currentState != null) {
            _selectItem(
              _fieldKey.currentState!,
              item,
            );
          }
          return KeyEventResult.handled;
        } else {
          if (_fieldKey.currentState != null) {
            _validateAndSyncInput(_fieldKey.currentState!);
          }
          _hideDropdown();
          return KeyEventResult.handled;
        }
      }
    }
    return KeyEventResult.ignored;
  }

  void _scrollToHighlight() {
    if (_scrollController.hasClients) {
      const double itemHeight = 40.0;
      final double targetPosition = _highlightedIndex * itemHeight;
      if (targetPosition < _scrollController.position.pixels) {
        _scrollController.animateTo(
          targetPosition,
          duration: const Duration(milliseconds: 100),
          curve: Curves.easeInOut,
        );
      } else if (targetPosition + itemHeight >
          _scrollController.position.pixels +
              _scrollController.position.viewportDimension) {
        _scrollController.animateTo(
          targetPosition +
              itemHeight -
              _scrollController.position.viewportDimension,
          duration: const Duration(milliseconds: 100),
          curve: Curves.easeInOut,
        );
      }
    }
  }

  void _selectItem(
      FormFieldState<String> field, MapEntry<String, String> entry) {
    if (_isSelecting) return;
    _isSelecting = true;
    _hasInteracted = true;
    try {
      _hideDropdown();
      if (widget.clearOnSelect) {
        _lastCommittedValue = null;
        field.didChange(null);
        _textEditingController.clear();
        _filterItems('');
      } else {
        _lastCommittedValue = entry.key;
        field.didChange(entry.key);
        _textEditingController.text = entry.value;
        _filteredItems = _allEntries.entries.toList();
      }
      widget.onChanged?.call(entry.key);
      _searchFocusNode.unfocus();
      _mainFocusNode.unfocus();
    } finally {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        _isSelecting = false;
      });
    }
  }

  @override
  void didUpdateWidget(CustomDropdownSearch oldWidget) {
    super.didUpdateWidget(oldWidget);
    
    // Only sync FormField when the actual selected value changes externally!
    if (widget.value != oldWidget.value) {
      _lastCommittedValue = widget.value;
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted && _fieldKey.currentState != null) {
          final currentState = _fieldKey.currentState!;
          if (widget.value == null && oldWidget.value != null) {
            _hasInteracted = false;
            currentState.reset();
          } else if (currentState.value != widget.value) {
            currentState.didChange(widget.value);
          }
        }
      });
    }

    // Keep display text in sync when value changes externally and user is not actively typing
    if (widget.value != oldWidget.value) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_searchFocusNode.hasFocus) {
          final displayValue = _getDisplayValue(widget.value);
          if (displayValue != _textEditingController.text) {
            _textEditingController.text = displayValue;
          }
          if (widget.value == null || widget.value!.isEmpty) {
            _filteredItems = _allEntries.entries.toList();
          }
        }
      });
    }

    if (widget.dropdownItems != oldWidget.dropdownItems ||
        widget.dropdownMap != oldWidget.dropdownMap) {
      if (!_searchFocusNode.hasFocus) {
        _filteredItems = _allEntries.entries.toList();
        final displayValue = _getDisplayValue(widget.value);
        if (displayValue != _textEditingController.text) {
          _textEditingController.text = displayValue;
        }
      }
      if (_overlayEntry != null && _overlayEntry!.mounted) {
        SchedulerBinding.instance.addPostFrameCallback((_) {
          if (mounted && _overlayEntry != null && _overlayEntry!.mounted) {
            _overlayEntry!.markNeedsBuild();
          }
        });
      }
    }
  }

  void _filterItems(String query) {
    setState(() {
      _highlightedIndex = 0;
      if (query.isEmpty) {
        _filteredItems = _allEntries.entries.toList();
      } else {
        final q = query.toLowerCase();
        _filteredItems = _allEntries.entries
            .where((entry) =>
                entry.value.toLowerCase().contains(q) ||
                entry.key.toLowerCase().contains(q))
            .toList();
      }
    });
    _safeMarkOverlayNeedsBuild();
  }

  void _toggleDropdown(FormFieldState<String> field) {
    if (_overlayEntry != null) {
      _hideDropdown();
    } else {
      _showDropdown(field);
    }
  }

  /// Intercepts trackpad/mouse-wheel scroll signals and forwards them directly
  /// to the [ScrollController], bypassing the TextField focus absorption.
  void _handlePointerScroll(PointerScrollEvent event) {
    if (!_scrollController.hasClients) return;
    final double scrollDelta = event.scrollDelta.dy;
    final double newOffset = (_scrollController.offset + scrollDelta).clamp(
      _scrollController.position.minScrollExtent,
      _scrollController.position.maxScrollExtent,
    );
    _scrollController.jumpTo(newOffset);
  }

  void _showDropdown(FormFieldState<String> field) {
    if (!widget.isEnabled) return;
    if (_closeActiveDropdown != null) {
      _closeActiveDropdown!();
    }
    _closeActiveDropdown = _hideDropdown;

    // Always show all options when opening the dropdown
    _filteredItems = _allEntries.entries.toList();

    final RenderObject? renderObject = context.findRenderObject();
    if (renderObject == null || renderObject is! RenderBox || !renderObject.attached) {
      return;
    }

    _highlightedIndex = 0;
    if (!widget.readOnly && !_searchFocusNode.hasFocus) {
      _searchFocusNode.requestFocus();
    }

    _overlayEntry = OverlayEntry(
      builder: (overlayContext) {
        if (!mounted) return const SizedBox.shrink();
        final currentRenderObject = context.findRenderObject();
        if (currentRenderObject == null ||
            currentRenderObject is! RenderBox ||
            !currentRenderObject.attached) {
          return const SizedBox.shrink();
        }
        final RenderBox activeRenderBox = currentRenderObject;
        final activeSize = activeRenderBox.size;
        final fieldGlobal = activeRenderBox.localToGlobal(Offset.zero);

        // Compute available space below and above the field, accounting for keyboard.
        const double kDropdownMaxHeight = 220;
        final view = WidgetsBinding.instance.platformDispatcher.views.first;
        final double screenHeight =
            view.physicalSize.height / view.devicePixelRatio;
        final double keyboardHeight =
            view.viewInsets.bottom / view.devicePixelRatio;

        final spaceBelow =
            screenHeight - fieldGlobal.dy - activeSize.height - keyboardHeight - 12;
        final spaceAbove = fieldGlobal.dy - 12;

        // Flexible placement: show above if space below is tight and there is more space above
        final showAbove =
            spaceBelow < kDropdownMaxHeight && spaceAbove > spaceBelow;
        final double availableSpace = showAbove ? spaceAbove : spaceBelow;
        final double effectiveMaxHeight = availableSpace.isFinite
            ? availableSpace.clamp(120.0, kDropdownMaxHeight)
            : kDropdownMaxHeight;

        // When opening upward, anchor the follower's bottom to the target's top.
        final Offset offset = showAbove
            ? const Offset(0, -6) // follower-bottom → target-top minus gap
            : Offset(0, activeSize.height + 6);
        final Alignment tAnchor =
            showAbove ? Alignment.topLeft : Alignment.topLeft;
        final Alignment fAnchor =
            showAbove ? Alignment.bottomLeft : Alignment.topLeft;

        return Positioned(
          width: (widget.menuWidth != null && widget.menuWidth! > activeSize.width)
              ? widget.menuWidth!
              : activeSize.width,
          child: CompositedTransformFollower(
            link: _layerLink,
            showWhenUnlinked: false,
            targetAnchor: tAnchor,
            followerAnchor: fAnchor,
            offset: offset,
            // Wrap overlay in TapRegion with the same groupId so
            // touches inside the dropdown are NOT treated as
            // "tap outside" the TextField, preventing focus loss.
            child: TapRegion(
              groupId: _groupId,
              child: Material(
                type: MaterialType.card,
                elevation: 6,
                borderRadius: BorderRadius.circular(12),
                color: widget.popupBgColor ?? (AppTheme.isDark(context) ? AppTheme.darkCardColor : Colors.white),
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onTap: () {}, // absorb taps inside overlay
                  child: Container(
                    decoration: BoxDecoration(
                      color: widget.popupBgColor ?? (AppTheme.isDark(context) ? AppTheme.darkCardColor : Colors.white),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        width: 1,
                        color: AppTheme.isDark(context) ? AppTheme.darkBorderColor : const Color(0xFF302861).withValues(alpha: 0.1),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: AppTheme.isDark(context)
                              ? Colors.black.withOpacity(0.3)
                              : const Color(0xFF302861).withValues(alpha: 0.08),
                          blurRadius: 16,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    constraints:
                        BoxConstraints(maxHeight: effectiveMaxHeight),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: _filteredItems.isEmpty
                              ? (widget.allowFreeText && _textEditingController.text.trim().isNotEmpty
                                  ? Material(
                                      color: Colors.transparent,
                                      child: InkWell(
                                        onTap: () {
                                          final customVal = _textEditingController.text.trim();
                                          if (_fieldKey.currentState != null) {
                                            _selectItem(
                                              _fieldKey.currentState!,
                                              MapEntry(customVal, customVal),
                                            );
                                          }
                                        },
                                        child: Padding(
                                          padding: const EdgeInsets.all(16.0),
                                          child: Row(
                                            children: [
                                              const Icon(Icons.add_circle_outline, size: 18, color: AppTheme.primaryColor),
                                              const SizedBox(width: 8),
                                              Expanded(
                                                child: Text(
                                                  context.tr(
                                                    'add_item',
                                                    fallback: 'Add "{item}"',
                                                    params: {
                                                      'item': _textEditingController.text.trim(),
                                                    },
                                                  ),
                                                  style: const TextStyle(
                                                    fontFamily: 'Inter',
                                                    fontSize: 13,
                                                    fontWeight: FontWeight.w600,
                                                    color: AppTheme.primaryColor,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    )
                                  : Container(
                                      padding: const EdgeInsets.all(16),
                                      alignment: Alignment.center,
                                      child: Builder(
                                        builder: (context) {
                                          String effectiveEmpty = widget.emptyMessage ?? '';
                                          if (effectiveEmpty.isEmpty) {
                                            final contextText = '${widget.label} ${widget.hint ?? ''}'.toLowerCase();
                                            if (_allEntries.isEmpty && (contextText.contains('bed') || contextText.contains('ward'))) {
                                              effectiveEmpty = 'No beds available in the selected ward.';
                                            } else {
                                              effectiveEmpty = context.tr(
                                                'no_matching_items_found',
                                                fallback: 'No matching items found',
                                              );
                                            }
                                          }
                                          return Text(
                                            effectiveEmpty,
                                            style: TextStyle(
                                              fontFamily: 'Inter',
                                              color: AppTheme.isDark(context) ? AppTheme.darkTextSecondaryColor : Colors.grey.shade500,
                                              fontSize: 13,
                                            ),
                                            textAlign: TextAlign.center,
                                          );
                                        },
                                      ),
                                    ))
                              : Listener(
                                  onPointerSignal: (event) {
                                    if (event is PointerScrollEvent) {
                                      _handlePointerScroll(event);
                                    }
                                  },
                                  child: ScrollConfiguration(
                                    // Allow trackpad pan gestures to scroll the list.
                                    behavior: _TrackpadAwareScrollBehavior(),
                                    child: Scrollbar(
                                      controller: _scrollController,
                                      thumbVisibility: true,
                                      interactive: true,
                                      child: ListView.builder(
                                        controller: _scrollController,
                                        shrinkWrap: true,
                                        physics: const ClampingScrollPhysics(),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 8,
                                      ),
                                      itemCount: _filteredItems.length,
                                      itemBuilder: (context, index) {
                                        final entry = _filteredItems[index];
                                        final isHighlighted =
                                            index == _highlightedIndex;
                                        final isSelected =
                                            entry.key == widget.value;
                                        final bool isDisabled =
                                            widget.disabledKeys?.contains(entry.key) ?? false;

                                        return Material(
                                          color: Colors.transparent,
                                          child: InkWell(
                                            splashFactory:
                                                NoSplash.splashFactory,
                                            onTap: () {
                                              if (isDisabled) {
                                                final msg = widget.disabledItemMessage ??
                                                    '${entry.key} is occupied and unavailable for conflicting schedules.';
                                                ScaffoldMessenger.of(context).hideCurrentSnackBar();
                                                ScaffoldMessenger.of(context).showSnackBar(
                                                  SnackBar(
                                                    content: Text(msg),
                                                    backgroundColor: Colors.red.shade700,
                                                    duration: const Duration(seconds: 3),
                                                  ),
                                                );
                                                return;
                                              }
                                              if (_fieldKey.currentState !=
                                                  null) {
                                                _selectItem(
                                                  _fieldKey.currentState!,
                                                  entry,
                                                );
                                              }
                                            },
                                            child: Container(
                                              width: double.infinity,
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                vertical: 10,
                                                horizontal: 8,
                                              ),
                                              decoration: BoxDecoration(
                                                borderRadius:
                                                    BorderRadius.circular(6),
                                                color: isDisabled
                                                    ? Colors.red.shade50.withOpacity(0.4)
                                                    : (isSelected
                                                        ? AppTheme.primaryColor.withOpacity(0.12)
                                                        : (isHighlighted
                                                            ? (AppTheme.isDark(context) ? Colors.white.withOpacity(0.06) : Colors.grey.shade100)
                                                            : Colors.transparent)),
                                              ),
                                              child: Row(
                                                children: [
                                                  if (isDisabled)
                                                    Padding(
                                                      padding: const EdgeInsets.only(right: 6),
                                                      child: Icon(Icons.block, size: 14, color: Colors.red.shade600),
                                                    ),
                                                  Expanded(
                                                    child: Text(
                                                      entry.value,
                                                      style:
                                                          TextStyle(
                                                        fontFamily: 'Inter',
                                                        color: isDisabled
                                                            ? Colors.red.shade700
                                                            : (isSelected
                                                                ? AppTheme.primaryColor
                                                                : (AppTheme.isDark(context) ? AppTheme.darkTextPrimaryColor : Colors.black87)),
                                                        fontSize: 14,
                                                        fontWeight: isSelected || isDisabled
                                                            ? FontWeight.w600
                                                            : FontWeight.w400,
                                                      ),
                                                    ),
                                                  ),
                                                  if (isDisabled)
                                                    Container(
                                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                      decoration: BoxDecoration(
                                                        color: Colors.red.shade100,
                                                        borderRadius: BorderRadius.circular(4),
                                                        border: Border.all(color: Colors.red.shade300),
                                                      ),
                                                      child: const Text(
                                                        'Occupied',
                                                        style: TextStyle(
                                                          color: Colors.red,
                                                          fontSize: 10,
                                                          fontWeight: FontWeight.bold,
                                                        ),
                                                      ),
                                                    )
                                                  else if (isSelected)
                                                    const Icon(
                                                      Icons.check,
                                                      size: 16,
                                                      color:
                                                          AppTheme.primaryColor,
                                                    ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        );
                                      },
                                      ),
                                    ),
                                  ),
                                ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );

    final overlay = Overlay.maybeOf(context);
    if (overlay != null && mounted) {
      overlay.insert(_overlayEntry!);
      if (mounted) setState(() {});
    }
  }

  /// Removes the overlay and resets tracking state WITHOUT calling setState.
  /// Safe to call from deactivate() and dispose().
  void _removeOverlaySilently() {
    if (_overlayEntry != null) {
      if (_overlayEntry!.mounted) {
        _overlayEntry!.remove();
      }
      _overlayEntry = null;
    }
    if (_closeActiveDropdown == _hideDropdown) {
      _closeActiveDropdown = null;
    }
    _highlightedIndex = 0;
  }

  void _hideDropdown() {
    _removeOverlaySilently();
    if (mounted) setState(() {});
  }

  @override
  void deactivate() {
    // Must NOT call setState here — deactivate is called during the build
    // phase when the widget is being removed from the tree (e.g. TabBarView
    // scrolling). Calling setState at this point causes the
    // "setState() called during build" assertion.
    _removeOverlaySilently();
    super.deactivate();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _searchFocusNode.removeListener(_onFocusChange);
    _mainFocusNode.removeListener(_onFocusChange);
    _removeOverlaySilently();
    _textEditingController.dispose();
    _searchFocusNode.dispose();
    _mainFocusNode.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_searchFocusNode.hasFocus) {
      final expectedDisplay = _getDisplayValue(widget.value);
      if (expectedDisplay.isEmpty &&
          (widget.value == null || widget.value!.isEmpty) &&
          _textEditingController.text.isNotEmpty) {
        _textEditingController.text = '';
      } else if (expectedDisplay.isNotEmpty &&
          _textEditingController.text != expectedDisplay &&
          (widget.value == null ||
              widget.value!.isEmpty ||
              _textEditingController.text.isEmpty ||
              _textEditingController.text == widget.value ||
              _allEntries.values.contains(_textEditingController.text) ||
              _allEntries.keys.any((k) =>
                  k.toLowerCase() ==
                  _textEditingController.text.toLowerCase()))) {
        _textEditingController.text = expectedDisplay;
      }
    }

    return Focus(
      focusNode: _mainFocusNode,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (widget.label.isNotEmpty) ...[
            Builder(
              builder: (context) {
                final hasTrailingStar = widget.label.trimRight().endsWith('*');
                final cleanLabel = hasTrailingStar
                    ? widget.label.replaceFirst(RegExp(r'\s*\*\s*$'), '')
                    : widget.label;
                final showStar = widget.requiredMark || hasTrailingStar;
                return Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: cleanLabel,
                        style: TextStyle(
                          fontFamily: 'Manrope',
                          color: AppTheme.isDark(context)
                              ? AppTheme.darkTextPrimaryColor
                              : Colors.grey.shade700,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (showStar)
                        const TextSpan(
                          text: ' *',
                          style: TextStyle(
                            color: Colors.red,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
            const SizedBox(height: 8),
          ],
          CompositedTransformTarget(
            link: _layerLink,
            child: FormField<String>(
              key: _fieldKey,
              initialValue: widget.value,
              autovalidateMode: widget.autovalidateMode ?? AutovalidateMode.onUserInteraction,
              validator: (val) {
                if (!widget.allowFreeText) {
                  final rawText = _textEditingController.text.trim();
                  if (rawText.isNotEmpty) {
                    final isKnown = _allEntries.entries.any((e) =>
                        e.key.toLowerCase() == rawText.toLowerCase() ||
                        e.value.toLowerCase() == rawText.toLowerCase());
                    if (!isKnown) {
                      return context.tr('select_valid_option');
                    }
                  }
                  if (val != null && val.trim().isNotEmpty) {
                    final isValid = _allEntries.containsKey(val) ||
                        _allEntries.containsValue(val);
                    if (!isValid) {
                      return context.tr('select_valid_option');
                    }
                  }
                }
                if (widget.validator != null) {
                  final rawText = _textEditingController.text.trim();
                  final effectiveVal = widget.allowFreeText
                      ? (rawText.isNotEmpty ? rawText : val)
                      : val;
                  return widget.validator!(effectiveVal);
                }
                return null;
              },
              builder: (field) {
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TapRegion(
                      groupId: _groupId,
                      onTapOutside: (_) {
                        if (_isSelecting) return;
                        final wasActive = _overlayEntry != null ||
                            _searchFocusNode.hasFocus ||
                            _mainFocusNode.hasFocus;
                        _hideDropdown();
                        if (!wasActive) return;
                        _hasInteracted = true;
                        if (_fieldKey.currentState != null) {
                          _validateAndSyncInput(_fieldKey.currentState!);
                        }
                        _searchFocusNode.unfocus();
                        _mainFocusNode.unfocus();
                      },
                      child: Container(
                        width: double.infinity,
                        height: widget.height,
                        clipBehavior: Clip.none,
                        decoration: BoxDecoration(
                          color: widget.isEnabled
                              ? (widget.fillColor ??
                                  (AppTheme.isDark(context)
                                      ? AppTheme.darkInputFillColor
                                      : const Color(0xFFF1F5F9)))
                              : (AppTheme.isDark(context)
                                  ? const Color(0xFF1E293B)
                                  : const Color(0xFFF9FAFB)),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            width: field.hasError
                                ? 1.5
                                : _searchFocusNode.hasFocus
                                    ? (widget.focusedBorderWidth ?? 1.4)
                                    : (widget.borderWidth ??
                                        (widget.borderColor != null
                                            ? 1.0
                                            : (AppTheme.isDark(context) ? 1.0 : 0))),
                            color: field.hasError
                                ? Colors.red
                                : _searchFocusNode.hasFocus
                                    ? (widget.focusedBorderColor ??
                                        AppTheme.primaryColor)
                                    : widget.isEnabled
                                        ? (widget.borderColor ??
                                            (AppTheme.isDark(context)
                                                ? AppTheme.darkBorderColor
                                                : Colors.transparent))
                                        : (AppTheme.isDark(context)
                                            ? AppTheme.darkBorderColor
                                            : const Color(0xFFE5E7EB)),
                          ),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _textEditingController,
                                focusNode: _searchFocusNode,
                                enabled: widget.isEnabled,
                                readOnly: widget.readOnly,
                                enableInteractiveSelection: !widget.readOnly,
                                textAlignVertical: TextAlignVertical.center,
                                mouseCursor: widget.readOnly
                                    ? SystemMouseCursors.click
                                    : SystemMouseCursors.text,
                                textInputAction: TextInputAction.done,
                                onTapOutside: (_) {},
                                maxLength: widget.maxLength,
                                buildCounter: (
                                  context, {
                                  required currentLength,
                                  required isFocused,
                                  maxLength,
                                }) =>
                                    null,
                                inputFormatters: widget.inputFormatters ??
                                    [
                                      if (widget.maxLength != null)
                                        LengthLimitingTextInputFormatter(
                                          widget.maxLength,
                                        ),
                                      FilteringTextInputFormatter.allow(
                                        RegExp(r'[a-zA-Z0-9\s.,/#\-\(\):]'),
                                      ),
                                    ],
                                decoration: InputDecoration(
                                  isDense: widget.height < 46,
                                  filled: false,
                                  fillColor: Colors.transparent,
                                  hintText: _effectiveHint,
                                  counterText: '',
                                  hintStyle: TextStyle(
                                    fontFamily: 'Inter',
                                    color: AppTheme.isDark(context)
                                        ? AppTheme.darkTextSecondaryColor.withOpacity(0.7)
                                        : const Color(0xFF9CA3AF),
                                    fontSize: widget.hintFontSize ??
                                        (widget.height < 46 ? 12.5 : 14),
                                  ),
                                  border: InputBorder.none,
                                  enabledBorder: InputBorder.none,
                                  focusedBorder: InputBorder.none,
                                  disabledBorder: InputBorder.none,
                                  errorBorder: InputBorder.none,
                                  focusedErrorBorder: InputBorder.none,
                                  contentPadding: EdgeInsets.symmetric(
                                    horizontal: widget.height < 46 ? 12 : 16,
                                    vertical: widget.height < 46 ? 8 : 14,
                                  ),
                                ),
                                style: TextStyle(
                                  fontFamily: 'Inter',
                                  color: widget.isEnabled
                                      ? (AppTheme.isDark(context)
                                          ? AppTheme.darkTextPrimaryColor
                                          : const Color(0xFF1E293B))
                                      : (AppTheme.isDark(context)
                                          ? AppTheme.darkTextSecondaryColor
                                          : Colors.grey.shade500),
                                  fontSize: widget.hintFontSize ??
                                      (widget.height < 46 ? 12.5 : 14),
                                  fontWeight: widget.height < 46
                                      ? FontWeight.w500
                                      : FontWeight.w400,
                                ),
                                onChanged: (val) {
                                  _hasInteracted = true;
                                  if (widget.allowFreeText) {
                                    field.didChange(val);
                                    widget.onChanged?.call(val);
                                  } else {
                                    MapEntry<String, String>? matched;
                                    for (final entry in _allEntries.entries) {
                                      if (entry.key.toLowerCase() ==
                                              val.trim().toLowerCase() ||
                                          entry.value.toLowerCase() ==
                                              val.trim().toLowerCase()) {
                                        matched = entry;
                                        break;
                                      }
                                    }
                                    if (matched != null) {
                                      _lastCommittedValue = matched.key;
                                      field.didChange(matched.key);
                                      widget.onChanged?.call(matched.key);
                                    } else {
                                      field.didChange(null);
                                      if (_lastCommittedValue != null) {
                                        _lastCommittedValue = null;
                                        widget.onChanged?.call(null);
                                      }
                                    }
                                  }
                                  _filterItems(val);
                                  if (_overlayEntry == null) {
                                    _showDropdown(field);
                                  }
                                },
                                onSubmitted: (_) {
                                  if (_fieldKey.currentState != null) {
                                    _validateAndSyncInput(_fieldKey.currentState!);
                                  }
                                  _hideDropdown();
                                },
                                onTap: () {
                                  _hasInteracted = true;
                                  _toggleDropdown(field);
                                },
                              ),
                            ),
                            GestureDetector(
                              onTap: widget.isEnabled
                                  ? () {
                                      _hasInteracted = true;
                                      _toggleDropdown(field);
                                    }
                                  : null,
                              child: Padding(
                                padding: EdgeInsets.only(
                                  right: widget.height < 46 ? 8 : 12,
                                ),
                                child: Icon(
                                  _overlayEntry != null
                                      ? Icons.keyboard_arrow_up_rounded
                                      : Icons.keyboard_arrow_down_rounded,
                                  size: widget.height < 46 ? 19 : 22,
                                  color: widget.isEnabled
                                      ? (AppTheme.isDark(context)
                                          ? AppTheme.darkTextSecondaryColor
                                          : const Color(0xFF302861))
                                      : (AppTheme.isDark(context)
                                          ? AppTheme.darkTextSecondaryColor.withOpacity(0.5)
                                          : Colors.grey.shade400),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (field.hasError)
                      Padding(
                        padding: const EdgeInsets.only(top: 4, left: 4),
                        child: Text(
                          field.errorText ?? "",
                          style: const TextStyle(
                            color: Colors.red,
                            fontSize: 11,
                            fontFamily: 'Inter',
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _TrackpadAwareScrollBehavior extends ScrollBehavior {
  @override
  Set<PointerDeviceKind> get dragDevices => {
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.trackpad,
        PointerDeviceKind.stylus,
        PointerDeviceKind.invertedStylus,
      };
}
