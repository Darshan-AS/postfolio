sealed class const Result<S, F>();

class const Success<S, F>(final S value) extends Result<S, F>;

class const Failure<S, F>(final F error) extends Result<S, F>;
