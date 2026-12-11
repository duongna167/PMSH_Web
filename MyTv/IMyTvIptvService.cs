using MyTv.Dto;

namespace MyTv
{
    public interface IMyTvIptvService
    {
        Task<(int HttpStatus, int MyTvCode, string Error)> UpdateCheckinInfoAsync(
            MyTvCheckinRequest request,
            string hotelId,
            CancellationToken cancellationToken);
    }
}
