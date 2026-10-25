import 'package:carousel_slider/carousel_slider.dart' as cs;
import 'package:flutter/material.dart';
import 'package:netpospricechecker/app_constants/images_paths.dart';
import 'package:netpospricechecker/models/images_model.dart';

class ImageSliderWidget extends StatelessWidget {
  const ImageSliderWidget({super.key, required this.imgList, this.idleWidget});
  final List<Item>? imgList;
  final Widget? idleWidget;
  @override
  Widget build(BuildContext context) {
    final items = imgList ?? const <Item>[];
    final idle = idleWidget ??
        Image.asset(ImagesPath.priceCheckAlertGif, fit: BoxFit.contain);
    if (items.isEmpty) return idle;
    final seconds = (items.first.duration ?? 10).clamp(1, 3600);
    return cs.CarouselSlider(
      options: cs.CarouselOptions(
          height: double.infinity,
          autoPlay: true,
          viewportFraction: 1,
          enlargeCenterPage: false,
          pauseAutoPlayOnTouch: false,
          pauseAutoPlayOnManualNavigate: false,
          scrollPhysics: const NeverScrollableScrollPhysics(),
          autoPlayCurve: Curves.easeInOut,
          autoPlayInterval: Duration(seconds: seconds)),
      items: [
        for (final item in items) ...[
          idle,
          SizedBox.expand(
              child: Image.network(item.imageUri ?? '',
                  fit: BoxFit.contain,
                  errorBuilder: (context, error, trace) => idle)),
        ]
      ],
    );
  }
}
