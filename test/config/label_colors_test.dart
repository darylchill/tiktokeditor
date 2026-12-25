import 'package:flutter_test/flutter_test.dart';
import 'package:tiktokeditor/config/label_colors.dart';

void main() {
  test('a label takes the color it names, in English or Tagalog', () {
    expect(labelColors('Something YELLOW'), labelColors('dilaw naman!'));
    expect(labelColors('Something yellow').fill, isNot(plainLabel.fill));
    expect(labelColors('Light blue'), isNot(labelColors('Blue')));
    expect(labelColors('Dark brown'), isNot(labelColors('Brown')));
  });

  test('dark colors get a white edge so they can be read', () {
    expect(labelColors('Itim').edge, '#fff');
    expect(labelColors('Puti').edge, '#000');
  });

  test('a label that names no color stays white', () {
    expect(labelColors('Merry Christmas'), plainLabel);
    expect(labelColors('Redeem tayo'), plainLabel);
  });
}
