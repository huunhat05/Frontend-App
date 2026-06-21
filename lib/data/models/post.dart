import 'package:flutter/material.dart';

/// Immutable model for a single feed post.
/// All per-post data that was previously spread across parallel arrays in
/// home_screen.dart lives here. Visual/gradient fields use Flutter types
/// directly — no JSON serialisation needed for mock data.
class Post {
  /// Display caption text (without hashtags).
  final String caption;

  /// Hashtag string shown below the caption, e.g. '#Lunch #Healthy'.
  final String hashtag;

  /// Number of likes at the time the post was loaded.
  final int likes;

  /// Number of comments at the time the post was loaded.
  final int comments;

  /// Material icon used as a placeholder for the food image.
  final IconData foodIcon;

  /// Gradient applied to the card container background.
  final Gradient cardGradient;

  /// Gradient applied to the food-image placeholder box.
  final Gradient imageGradient;

  /// Display date string, e.g. '08:30  •  17/06/2026'.
  final String date;

  const Post({
    required this.caption,
    required this.hashtag,
    required this.likes,
    required this.comments,
    required this.foodIcon,
    required this.cardGradient,
    required this.imageGradient,
    required this.date,
  });

  @override
  String toString() =>
      'Post(likes: $likes, comments: $comments, hashtag: $hashtag)';
}
