using System.Buffers.Binary;
using System.Globalization;
using System.Text.RegularExpressions;

namespace HuneLockerAgent;

public sealed record HuneMemory(int CardNo, int AddressMode, int TimeMode, int PassLevel,
 int PackedRoom, int Door, DateTime? ExpiresAt, DateTime? StartsAt = null);

static class HuneCardLayout {
 public static HuneMemory Decode(byte[] bytes) {
  if(bytes.Length<48)throw new ArgumentException("Hune card payload requires three 16-byte blocks.");
  int timeMode=bytes[3]>>5;
  DateTime? expires=null;
  if(timeMode is 0 or 1) {
   int year=2000+(bytes[9]>>1),month=((bytes[9]&1)<<3)|(bytes[10]>>5),day=bytes[10]&31;
   int hour=timeMode==1?0:bytes[11]>>3;
   int minute=timeMode==1?0:((bytes[11]&7)<<3)|(bytes[12]>>5);
   int second=timeMode==1?0:(bytes[12]&31)*2;
   try{expires=new DateTime(year,month,day,hour,minute,second);}catch(ArgumentOutOfRangeException){}
  }
  DateTime? starts=null;
  if(timeMode==2){ starts=DecodeWindow(bytes,9); expires=DecodeWindow(bytes,12); }
  return new(BinaryPrimitives.ReadInt32BigEndian(bytes.AsSpan(4,4)),bytes[2]>>6,timeMode,
   (bytes[3]>>2)&7,BinaryPrimitives.ReadUInt16LittleEndian(bytes.AsSpan(18,2)),bytes[20],expires,starts);
 }
 static DateTime? DecodeWindow(byte[] b,int offset) {
  try{return new DateTime(2000+(b[offset]>>1),((b[offset]&1)<<3)|(b[offset+1]>>5),b[offset+1]&31,b[offset+2]>>3,(b[offset+2]&7)*8,0);}catch(ArgumentOutOfRangeException){return null;}
 }
 internal static DateTime WindowTime(DateTime value)=>new(value.Year,value.Month,value.Day,value.Hour,value.Minute/8*8,0);
 public static HuneMemory Expected(int cardNo,string address,DateTime expiry,int timeMode=0) {
  if(!Regex.IsMatch(address,"^[0-9]{11}$"))throw new ArgumentException("Expected a configured 11-digit address.");
  int a=int.Parse(address.AsSpan(2,2)),b=int.Parse(address.AsSpan(4,2)),c=int.Parse(address.AsSpan(6,3));
  return new(cardNo,0,timeMode,3,((a-1)*32+b-1)*100+c,int.Parse(address.AsSpan(9,2)),
   timeMode==2?WindowTime(expiry):timeMode==1?expiry.Date:new DateTime(expiry.Ticks-expiry.Ticks%TimeSpan.FromSeconds(2).Ticks));
 }
 public static bool Matches(HuneMemory? actual,int cardNo,string address,DateTime expiry,int timeMode) {
  if(actual is null||actual.ExpiresAt is null||actual.AddressMode!=0||actual.PassLevel!=3||actual.TimeMode!=timeMode)return false;
  var expected=Expected(cardNo,address,expiry,timeMode);
  return actual.CardNo==expected.CardNo&&actual.PackedRoom==expected.PackedRoom&&actual.Door==expected.Door&&actual.ExpiresAt==expected.ExpiresAt;
 }
}
