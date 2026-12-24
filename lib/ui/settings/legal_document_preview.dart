import 'legal_document_screen.dart';

// Figma 검수용 내용으로, 앱 라우터는 디버그 빌드에만 전달한다.
const legalPreviewEffectiveDate = '시행일 2026년 11월 1일';

const termsPreviewSections = [
  LegalSection(
    heading: '제1조 (목적)',
    body: '이 약관은 Reply가 제공하는 AI 답글 키보드 서비스의 이용 조건과 절차를 정해요.',
  ),
  LegalSection(
    heading: '제2조 (서비스 내용)',
    body: '회사는 리뷰 답글 생성, 말투 학습, 기본 문구, 월별 리포트 기능을 제공해요.',
  ),
  LegalSection(
    heading: '제3조 (무료 답글과 광고)',
    body: '매월 1일 무료 답글 30회가 채워지고, 광고를 보면 답글을 더 받을 수 있어요.',
  ),
  LegalSection(
    heading: '제4조 (이용자의 의무)',
    body: '이용자는 생성된 답글을 게시하기 전에 내용을 확인할 책임이 있어요.',
  ),
];

const privacyPreviewSections = [
  LegalSection(
    heading: '수집하는 정보',
    body: '가게 이름, 업종, 메뉴, 연락처, 답글 생성에 쓴 리뷰 원문과 생성된 답글, 말투 학습용 과거 답글.',
  ),
  LegalSection(
    heading: '키보드 입력',
    body: 'Reply 키보드에 입력한 문장은 따로 모으거나 저장하지 않아요. 리뷰는 [리뷰 붙여넣기]를 누를 때만 읽어요.',
  ),
  LegalSection(
    heading: '보관 기간',
    body: '답글 기록은 삭제하거나 탈퇴할 때까지 보관하고, 탈퇴하면 바로 삭제해요.',
  ),
  LegalSection(heading: '문의', body: '개인정보 관련 문의는 마이 > 고객센터로 보내 주세요.'),
];
