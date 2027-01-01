extension SQLiteStorageEngine {
    public enum KeyError: Swift.Error, Equatable {
        case embeddedNUL
    }
}
