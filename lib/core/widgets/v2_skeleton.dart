import 'package:flutter/material.dart';
import 'skeleton.dart'; // re-use existing Skeleton widget

class V2SkeletonRow extends StatelessWidget {
  const V2SkeletonRow({super.key});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Skeleton(width: 40, height: 40, borderRadius: 20),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: const [
              Skeleton(height: 14),
              SizedBox(height: 6),
              Skeleton(width: 120, height: 11),
            ],
          ),
        ),
      ],
    );
  }
}

class V2SkeletonList extends StatelessWidget {
  const V2SkeletonList({super.key, this.count = 4});
  final int count;

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      physics: const NeverScrollableScrollPhysics(),
      shrinkWrap: true,
      itemCount: count,
      itemBuilder: (context, i) => const Padding(
        padding: EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: V2SkeletonRow(),
      ),
    );
  }
}
