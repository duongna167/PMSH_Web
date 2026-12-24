namespace FrontDesk.Hune;
internal sealed record HuneIssueData(int CardNo,string Address,string RoomPass,DateTime InAt,DateTime OutAt,string BookingRoom,string GuestName,bool TerminateOld,string? PreviousRoomPass,bool OpenBolt);
