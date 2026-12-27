import Foundation

/// 작성하던 리뷰와 답글 후보를 다시 보여 줘도 되는 입력창인지 정합니다.
public enum DraftRestore {
  /// 빈 입력창은 앞뒤 글과 입력 설정으로 구분할 수 없어 문서 ID가 같을 때만 복원합니다.
  public static func allows(saved: UUID, current: UUID?, secure: Bool) -> Bool {
    saved == current && !secure
  }
}
