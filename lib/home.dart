import 'package:flutter/material.dart';
import 'visual.dart';

class ShowroomHome extends StatelessWidget {
  final VoidCallback onSell, onManage;
  const ShowroomHome({super.key, required this.onSell, required this.onManage});
  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 452),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 30),
        children: [
          const Text(
            'SELECT A TASK',
            style: TextStyle(
              color: brass,
              letterSpacing: 2,
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),
          Material(
            clipBehavior: Clip.antiAlias,
            borderRadius: BorderRadius.circular(20),
            color: ink,
            child: InkWell(
              onTap: onSell,
              child: Column(
                children: [
                  const AspectRatio(
                    aspectRatio: 1.85,
                    child: SizedBox.expand(child: PiecePhoto(asset: 'pearl')),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(20),
                    child: Row(
                      children: [
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Sell',
                                style: TextStyle(
                                  fontSize: 30,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                              SizedBox(height: 4),
                              Text(
                                'Select jewellery and prepare a quote',
                                style: TextStyle(
                                  color: Color(0xffd3e0de),
                                  fontSize: 15,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        const CircleAvatar(
                          backgroundColor: Color(0xffecd6ad),
                          child: Icon(Icons.arrow_forward, color: ink),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          CollectionRow(
            'Manage Categories',
            'Photos, pricing and discounts',
            'ring',
            onManage,
          ),
        ],
      ),
    ),
  );
}
