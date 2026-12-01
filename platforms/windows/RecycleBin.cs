using System.IO;
using System.Runtime.InteropServices;

internal static class RecycleBin
{
    private static readonly Guid OperationClass = new("3ad05575-8857-4850-9277-11b85bdb8e09");

    internal static void Move(string path)
    {
        var itemInterface = new Guid("43826d1e-e718-42ee-bc55-a1e261c37bfe");
        Marshal.ThrowExceptionForHR(SHCreateItemFromParsingName(path, IntPtr.Zero, ref itemInterface, out var item));
        try
        {
            var operation = (IFileOperation)Activator.CreateInstance(Type.GetTypeFromCLSID(OperationClass)!)!;
            try
            {
                const uint RecycleOnly = 0x00080000;

                operation.SetOperationFlags(RecycleOnly);
                operation.DeleteItem(item, IntPtr.Zero);
                operation.PerformOperations();
                operation.GetAnyOperationsAborted(out bool aborted);
                if (aborted || File.Exists(path) || Directory.Exists(path))
                    throw new IOException("The item was not recycled.");
            }
            finally { Marshal.ReleaseComObject(operation); }
        }
        finally { Marshal.ReleaseComObject(item); }
    }

    [DllImport("shell32.dll", CharSet = CharSet.Unicode, ExactSpelling = true)]
    private static extern int SHCreateItemFromParsingName(string path, IntPtr bindingContext,
        ref Guid interfaceId, [MarshalAs(UnmanagedType.Interface)] out object item);

    [ComImport, Guid("947aab5f-0a5c-4c13-b4d6-4bf7836fc9f8"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    private interface IFileOperation
    {
        void Advise();
        void Unadvise();
        void SetOperationFlags(uint flags);
        void SetProgressMessage();
        void SetProgressDialog();
        void SetProperties();
        void SetOwnerWindow();
        void ApplyPropertiesToItem();
        void ApplyPropertiesToItems();
        void RenameItem();
        void RenameItems();
        void MoveItem();
        void MoveItems();
        void CopyItem();
        void CopyItems();
        void DeleteItem([MarshalAs(UnmanagedType.Interface)] object item, IntPtr sink);
        void DeleteItems();
        void NewItem();
        void PerformOperations();
        void GetAnyOperationsAborted([MarshalAs(UnmanagedType.Bool)] out bool aborted);
    }
}
