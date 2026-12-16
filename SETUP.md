# Setup Battle Brothers Co-op / Battle Brothers Co-op Setup

## ���᪨�

Setup ᮧ���� �⤥���� ����� �� 㦥 ��⠭�������� ����� Battle Brothers GOG 1.5.0.15. ������ ���, ��࠭���� � ��⥬�� ���� �� �室�� � �����. ���� ��⠭���� � �� ��࠭���� ������� ��� ���������.

- ����騩 १����: �� ����� �� ���� ����� ��諠 ᮧ����� ���, ����񭭮� ������祭��, ��騩 ��� � ࠧ���쭮� ��࠭����.
- ��� ��ண� �� �㦭� ��� ᮡ�⢥���� ��⠭�������� ����� �㦭�� ���ᨨ. Setup �஢���� SHA-256 ���� � ��⠭���������� �� ��ᮢ�������.
- ��᫥ ��⠭���� �ᯮ������ ��� `Battle Brothers - Co-op`; � ����� �롨��� <������� ����> ��� <���� ����>. ��室 �१ Radmin �� ���� �� ��� �� ���⢥ত�.
- ��� ९����਩ ᮤ�ন� ��室�� ���, � �� ��⮢� ����ਡ�⨢. ��ਯ�� QA �㦭� �����쭮 �����⮢����� 䠩�� ����, �஢�७�� �����㬥��� � ������� �楯�. �� �㡫���� 䠩�� ᠬ�� ����, �������� �ਯ��, ��ୠ��, ��࠭���� ��� ����.

## English

Setup creates a separate copy from an existing Battle Brothers GOG 1.5.0.15 installation. The package does not contain the game, saves, or session secrets. Setup leaves the original installation and its saves alone.

- Current result: the clean copy passed world creation, protected handoff, a shared battle, and separate saves on one PC.
- The second PC needs its own installation of the pinned version; Setup checks the game's SHA-256 and stops if it differs.
- Open the `Battle Brothers - Co-op` shortcut after installation, then choose Host or Find Game. A real two-PC Radmin session is still unverified.
- This repository contains source code, not a finished installer. The QA script requires local mod build files, pinned tools, and a local recipe. Do not publish original game files, extracted scripts, logs, saves, or keys.
